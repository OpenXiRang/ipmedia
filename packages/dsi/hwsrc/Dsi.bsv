package Dsi;

import RegIf::*;
import SerdesAbi::*;

// MIPI DSI 24-bit Hamming SECDED ECC generator.
function Bit#(6) dsiHeaderEcc(Bit#(24) d);
  Bit#(1) p0 = d[0]^d[1]^d[2]^d[4]^d[5]^d[7]^d[10]^d[11]^d[13]^d[16]^d[20]^d[21]^d[22]^d[23];
  Bit#(1) p1 = d[0]^d[1]^d[3]^d[4]^d[6]^d[8]^d[10]^d[12]^d[14]^d[17]^d[20]^d[21]^d[22]^d[23];
  Bit#(1) p2 = d[0]^d[2]^d[3]^d[5]^d[6]^d[9]^d[11]^d[12]^d[15]^d[18]^d[20]^d[21]^d[22];
  Bit#(1) p3 = d[1]^d[2]^d[3]^d[7]^d[8]^d[9]^d[13]^d[14]^d[15]^d[19]^d[20]^d[21]^d[23];
  Bit#(1) p4 = d[4]^d[5]^d[6]^d[7]^d[8]^d[9]^d[16]^d[17]^d[18]^d[19]^d[20]^d[22]^d[23];
  Bit#(1) p5 = d[10]^d[11]^d[12]^d[13]^d[14]^d[15]^d[16]^d[17]^d[18]^d[19]^d[21]^d[22]^d[23];
  return {p5, p4, p3, p2, p1, p0};
endfunction

// Single-bit ECC correction via syndrome lookup.
function Bit#(24) dsiEccCorrect(Bit#(24) d, Bit#(6) rxEcc);
  Bit#(6) syn = dsiHeaderEcc(d) ^ rxEcc;
  case (syn)
    6'h07: return d ^ 24'h000001;
    6'h0b: return d ^ 24'h000002;
    6'h0d: return d ^ 24'h000004;
    6'h0e: return d ^ 24'h000008;
    6'h13: return d ^ 24'h000010;
    6'h15: return d ^ 24'h000020;
    6'h16: return d ^ 24'h000040;
    6'h19: return d ^ 24'h000080;
    6'h1a: return d ^ 24'h000100;
    6'h1c: return d ^ 24'h000200;
    6'h23: return d ^ 24'h000400;
    6'h25: return d ^ 24'h000800;
    6'h26: return d ^ 24'h001000;
    6'h29: return d ^ 24'h002000;
    6'h2a: return d ^ 24'h004000;
    6'h2c: return d ^ 24'h008000;
    6'h31: return d ^ 24'h010000;
    6'h32: return d ^ 24'h020000;
    6'h34: return d ^ 24'h040000;
    6'h38: return d ^ 24'h080000;
    6'h1f: return d ^ 24'h100000;
    6'h2f: return d ^ 24'h200000;
    6'h37: return d ^ 24'h400000;
    6'h3b: return d ^ 24'h800000;
    default: return d;
  endcase
endfunction

// MIPI DSI reflected CRC-16-CCITT (poly 0x8408, init 0xFFFF).
function Bit#(16) dsiCrc16Step(Bit#(16) crc, Bit#(8) b);
  Bit#(16) c = crc ^ zeroExtend(b);
  for (Integer i = 0; i < 8; i = i + 1)
    c = (c[0] == 1'b1) ? ((c >> 1) ^ 16'h8408) : (c >> 1);
  return c;
endfunction

interface DsiIfc;
  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload);
endinterface

interface DsiHostIfc;
  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload);
  method Action   startLongPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) wordCount);
  method Action   pushPayload(Bit#(8) b);
  method Action   setLpEscape(Bool esc, Bool ulps);
  method Bit#(16) crc16;
  method Bit#(16) remBytes;
  method Bit#(32) lastHeader;
  method Bool     txActiveHs;
  method Bit#(8)  txByteHs;
  method Bool     txLpEsc;
  method Bool     txUlps;
endinterface

module mkDsiHost(DsiHostIfc);
  Reg#(Bit#(32)) hdrR   <- mkReg(0);
  Reg#(Bit#(16)) remR   <- mkReg(0);
  Reg#(Bit#(16)) crcR   <- mkReg(16'hFFFF);
  Reg#(Bool)     hsR    <- mkReg(False);
  Reg#(Bit#(8))  txB    <- mkReg(0);
  Reg#(Bool)     escR   <- mkReg(False);
  Reg#(Bool)     ulpsR  <- mkReg(False);

  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload);
    Bit#(24) hdr = {payload, vc, dt};
    return {2'b00, dsiHeaderEcc(hdr), hdr};
  endmethod

  method Action startLongPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) wordCount);
    Bit#(24) hdr = {wordCount, vc, dt};
    hdrR  <= {2'b00, dsiHeaderEcc(hdr), hdr};
    remR  <= wordCount;
    crcR  <= 16'hFFFF;
    hsR   <= (wordCount > 0);
    escR  <= False;
    ulpsR <= False;
  endmethod

  method Action pushPayload(Bit#(8) b);
    if (remR > 0) begin
      crcR <= dsiCrc16Step(crcR, b);
      txB  <= b;
      remR <= remR - 16'd1;
      if (remR == 16'd1) hsR <= False;
    end
  endmethod

  method Action setLpEscape(Bool esc, Bool ulps);
    escR  <= esc;
    ulpsR <= ulps;
    if (esc || ulps) hsR <= False;
  endmethod

  method Bit#(16) crc16      = crcR;
  method Bit#(16) remBytes   = remR;
  method Bit#(32) lastHeader = hdrR;
  method Bool     txActiveHs = hsR;
  method Bit#(8)  txByteHs   = txB;
  method Bool     txLpEsc    = escR;
  method Bool     txUlps     = ulpsR;
endmodule

module mkDsi(DsiIfc);
  DsiHostIfc host <- mkDsiHost;
  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload) = host.buildShortPkt(dt, vc, payload);
endmodule

typedef struct { Bit#(0) none; } DsiCfg;

interface DsiNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkDsiNode#(DsiCfg cfg)(DsiNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  DsiHostIfc core <- mkDsiHost;
  Reg#(Bit#(32)) hdrR <- mkReg(0);
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        case (off)
          8'h00: hdrR <= core.buildShortPkt(wd[5:0], wd[7:6], wd[23:8]);
          8'h04: core.startLongPkt(wd[5:0], wd[7:6], wd[23:8]);
          8'h08: core.pushPayload(wd[7:0]);
          8'h0c: core.setLpEscape(wd[0] == 1, wd[1] == 1);
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = hdrR;
          8'h04: rd = core.lastHeader;
          8'h08: rd = {core.remBytes, core.crc16};
          8'h0c: rd = {21'd0, pack(core.txUlps), pack(core.txLpEsc), pack(core.txActiveHs), core.txByteHs};
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule

endpackage
