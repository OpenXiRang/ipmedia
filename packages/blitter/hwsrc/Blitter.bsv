package Blitter;

function Bit#(8) blendChan(Bit#(8) src, Bit#(8) dst, Bit#(8) alpha);
  Bit#(16) a  = zeroExtend(alpha);
  Bit#(16) ia = 16'd255 - a;
  Bit#(16) s  = zeroExtend(src) * a + zeroExtend(dst) * ia + 16'd128;
  return truncate(s >> 8);
endfunction

function Bool addrInBounds(Bit#(32) base, Bit#(32) size, Bit#(32) addr, Bit#(16) len);
  Bit#(33) endA = zeroExtend(addr) + zeroExtend(len);
  Bit#(33) limA = zeroExtend(base) + zeroExtend(size);
  return (addr >= base) && (endA <= limA);
endfunction

interface BlitterIfc;
  method Action configure(Bit#(32) base, Bit#(32) span);
  method Bool   checkBurst(Bit#(32) addr, Bit#(16) len);
endinterface

module mkBlitter(BlitterIfc);
  Reg#(Bit#(32)) fbBase <- mkReg(0);
  Reg#(Bit#(32)) fbSpan <- mkReg(0);
  method Action configure(Bit#(32) base, Bit#(32) span);
    fbBase <= base; fbSpan <= span;
  endmethod
  method Bool checkBurst(Bit#(32) addr, Bit#(16) len) = addrInBounds(fbBase, fbSpan, addr, len);
endmodule
import RegIf::*;

typedef struct { Bit#(0) none; } BlitterCfg;

interface BlitterNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkBlitterNode#(BlitterCfg cfg)(BlitterNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  BlitterIfc core <- mkBlitter;
  Reg#(Bit#(32)) baseR <- mkReg(0);
  Reg#(Bit#(32)) spanR <- mkReg(0);
  Reg#(Bit#(32)) addrR <- mkReg(0);
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        case (off)
          8'h00: begin baseR <= wd; core.configure(wd, spanR); end
          8'h04: begin spanR <= wd; core.configure(baseR, wd); end
          8'h08: addrR <= wd;
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = baseR;
          8'h04: rd = spanR;
          8'h08: rd = zeroExtend(pack(core.checkBurst(addrR, 16'd64)));
          8'h0c: rd = zeroExtend(blendChan(addrR[7:0], addrR[15:8], addrR[23:16]));
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule
endpackage

