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
endpackage
