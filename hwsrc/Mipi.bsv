package Mipi;

import ConfigReg::*;
import RegIf::*;
import MipiRegs::*;
import MipiEcc::*;

typedef struct {
  String mode;
} MipiCfg;

interface MipiIfc#(numeric type aw, numeric type dw, numeric type fifoDepth);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkMipi#(MipiCfg cfg)(MipiIfc#(aw, dw, fifoDepth))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 32, dw));

  MipiRegsIfc#(aw, dw) r <- mkMipiRegs;

  Integer nDepth = valueOf(fifoDepth);
  Bool isDsi = (cfg.mode == "dsi");

  Reg#(Bit#(32)) pktR    <- mkConfigReg(0);
  Reg#(Bit#(16)) crcR    <- mkConfigReg(16'hFFFF);
  Reg#(Bit#(32)) payOutR <- mkConfigReg(0);
  Reg#(Bool)     hdrOkR  <- mkConfigReg(False);
  Reg#(Bool)     fix1R   <- mkConfigReg(False);
  Reg#(Bool)     err2R   <- mkConfigReg(False);
  Reg#(Bit#(8))  rxCntR  <- mkConfigReg(0);

  Reg#(Bool)     cmdP[2] <- mkCReg(2, False);
  Reg#(Bit#(8))  cmdV[2] <- mkCReg(2, 0);
  Reg#(Bool)     payP[2] <- mkCReg(2, False);
  Reg#(Bit#(32)) payV[2] <- mkCReg(2, 0);

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bit#(16) nd16 = fromInteger(nDepth);
    r.arch_id_in(32'h0600_006D);
    r.cap_in({ 15'b0, pack(isDsi), nd16 });
    r.version_in(32'h0001_0000);
    r.pkt_word_in(pktR);
    r.crc_val_in(zeroExtend(crcR));
    r.pay_out_in(payOutR);
    r.sts_in({ 16'b0, rxCntR, 5'b0, pack(err2R), pack(fix1R), pack(hdrOkR) });
  endrule

  rule step_mipi;
    if (cmdP[0]) begin
      cmdP[0] <= False;
      Bit#(8) c = cmdV[0];
      Bit#(24) d = r.hdr_in[23:0];
      Bit#(6) ecc = mipiEcc(d);
      Bit#(24) rxD = d;
      if (c[1] == 1'b1) rxD = rxD ^ 24'h000008; // inject 1-bit flip at bit3
      if (c[2] == 1'b1) rxD = rxD ^ 24'h000011; // inject 2-bit flip
      Bit#(6) syn = mipiEcc(rxD) ^ ecc;
      if (syn == 0) begin
        pktR   <= { 2'b0, ecc, rxD };
        hdrOkR <= True; fix1R <= False; err2R <= False;
      end else begin
        let corr = mipiEccCorrect(rxD, syn, r.ctrl[1] == 1'b1);
        Bit#(24) fixed = tpl_1(corr);
        Bool single = tpl_2(corr);
        pktR <= { 2'b0, ecc, fixed };
        if (single) begin
          hdrOkR <= True; fix1R <= True; err2R <= False;
        end else begin
          hdrOkR <= False; fix1R <= False; err2R <= True;
        end
      end
      crcR <= 16'hFFFF;
    end else if (payP[0]) begin
      payP[0] <= False;
      payOutR <= payV[0];
      crcR    <= mipiCrc16(crcR, payV[0]);
      rxCntR  <= rxCntR + 1;
    end
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write && r.ctrl[0] == 1'b1) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h08) begin
          cmdP[1] <= True;
          cmdV[1] <= v[7:0];
        end else if (a == 8'h0C) begin
          payP[1] <= True;
          payV[1] <= v;
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = (hdrOkR || err2R) && (r.ctrl[2] == 1'b1);
endmodule

endpackage
