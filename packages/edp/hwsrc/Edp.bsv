package Edp;

import RegIf::*;
import SerdesAbi::*;

// DisplayPort/eDP Transfer Unit micro-packet framer (Mvid/Nvid) & Manchester-II AUX channel.
interface EdpIfc;
  method Action   setTuSize(Bit#(7) validSym, Bit#(7) tuTotal);
  method Bit#(7)  tuValid;
  method Bool     auxTimedOut;
  method Action   auxStep(Bool active, Bool rsp);
endinterface

interface EdpLinkIfc;
  method Action   setTuSize(Bit#(7) validSym, Bit#(7) tuTotal);
  method Action   setMnVid(Bit#(24) mvid, Bit#(24) nvid);
  method Action   tuTick;
  method Bool     tuActivePixel;
  method Bool     tuFillBlank;
  method Bit#(7)  tuValid;
  method Bit#(7)  tuTotal;
  method Bit#(24) mvid;
  method Bit#(24) nvid;
  method Action   auxStart(Bit#(20) addr, Bit#(8) len);
  method Action   auxStep(Bool active, Bool rsp);
  method Bool     auxTimedOut;
  method Bool     auxBusy;
  method Bit#(1)  auxManchBit;
endinterface

module mkEdpLink(EdpLinkIfc);
  Reg#(Bit#(7))  vSym  <- mkReg(32);
  Reg#(Bit#(7))  tot   <- mkReg(64);
  Reg#(Bit#(7))  tuCnt <- mkReg(0);
  Reg#(Bit#(24)) mvidR <- mkReg(24'h000800);
  Reg#(Bit#(24)) nvidR <- mkReg(24'h008000);
  Reg#(Bit#(8))  tout  <- mkReg(0);
  Reg#(Bool)     tErr  <- mkReg(False);
  Reg#(Bool)     aBusy <- mkReg(False);
  Reg#(Bit#(20)) aAddr <- mkReg(0);
  Reg#(Bit#(5))  aBit  <- mkReg(0);
  Reg#(Bit#(1))  aHalf <- mkReg(0);

  method Action setTuSize(Bit#(7) validSym, Bit#(7) tuTotal);
    Bit#(7) effTot = (tuTotal == 0) ? 7'd64 : tuTotal;
    tot  <= effTot;
    vSym <= (validSym <= effTot) ? validSym : effTot;
  endmethod

  method Action setMnVid(Bit#(24) mvid, Bit#(24) nvid);
    mvidR <= mvid;
    nvidR <= (nvid == 0) ? 24'd1 : nvid;
  endmethod

  method Action tuTick;
    tuCnt <= (tuCnt + 7'd1 >= tot) ? 7'd0 : (tuCnt + 7'd1);
  endmethod

  method Bool     tuActivePixel = (tuCnt < vSym);
  method Bool     tuFillBlank   = (tuCnt >= vSym);
  method Bit#(7)  tuValid       = vSym;
  method Bit#(7)  tuTotal       = tot;
  method Bit#(24) mvid          = mvidR;
  method Bit#(24) nvid          = nvidR;

  method Action auxStart(Bit#(20) addr, Bit#(8) len);
    aAddr <= addr;
    aBusy <= True;
    aBit  <= 0;
    aHalf <= 0;
    tout  <= 0;
    tErr  <= False;
  endmethod

  method Action auxStep(Bool active, Bool rsp);
    if (!active || rsp) begin
      tout  <= 0;
      tErr  <= False;
      aBusy <= False;
    end else if (tout == 8'hFF) begin
      tErr  <= True;
      aBusy <= False;
    end else begin
      tout  <= tout + 8'd1;
      aHalf <= ~aHalf;
      if (aHalf == 1'b1) aBit <= (aBit == 5'd19) ? 5'd0 : (aBit + 5'd1);
    end
  endmethod

  method Bool    auxTimedOut = tErr;
  method Bool    auxBusy     = aBusy;
  method Bit#(1) auxManchBit = aAddr[aBit] ^ aHalf;
endmodule

module mkEdp(EdpIfc);
  EdpLinkIfc core <- mkEdpLink;
  method Action  setTuSize(Bit#(7) validSym, Bit#(7) tuTotal) = core.setTuSize(validSym, tuTotal);
  method Bit#(7) tuValid     = core.tuValid;
  method Bool    auxTimedOut = core.auxTimedOut;
  method Action  auxStep(Bool active, Bool rsp) = core.auxStep(active, rsp);
endmodule

typedef struct { Bit#(0) none; } EdpCfg;

interface EdpNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkEdpNode#(EdpCfg cfg)(EdpNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  EdpLinkIfc core <- mkEdpLink;
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        case (off)
          8'h00: core.setTuSize(wd[6:0], wd[14:8]);
          8'h04: core.auxStep(wd[0] == 1, wd[1] == 1);
          8'h08: core.setMnVid(wd[23:0], core.nvid);
          8'h0c: core.setMnVid(core.mvid, wd[23:0]);
          8'h10: core.auxStart(wd[19:0], wd[27:20]);
          8'h14: core.tuTick;
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = {17'd0, core.tuTotal, 1'b0, core.tuValid};
          8'h04: rd = {27'd0, core.auxManchBit, pack(core.auxBusy), pack(core.tuFillBlank), pack(core.tuActivePixel), pack(core.auxTimedOut)};
          8'h08: rd = zeroExtend(core.mvid);
          8'h0c: rd = zeroExtend(core.nvid);
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule

endpackage
