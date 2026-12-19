package Isp;

typedef struct { Bit#(12) r; Bit#(12) g; Bit#(12) b; Bool sof; Bool eol; } RgbPixel deriving (Bits, Eq, FShow);

interface IspIfc;
  method Action enqRaw(Bit#(12) px, Bool sof, Bool eol);
  method Bool   canEnq;
  method Bool   outValid;
  method RgbPixel firstOut;
  method Action deqOut;
endinterface

module mkIsp#(Bit#(12) blackLevel, Bit#(8) awbGainR, Bit#(8) awbGainB)(IspIfc);
  Reg#(Bool)     v <- mkReg(False);
  Reg#(RgbPixel) p <- mkReg(unpack(0));

  method Action enqRaw(Bit#(12) px, Bool sof, Bool eol) if (!v);
    Bit#(12) sub = (px > blackLevel) ? (px - blackLevel) : 0;
    Bit#(20) gr  = zeroExtend(sub) * zeroExtend(awbGainR);
    Bit#(20) gb  = zeroExtend(sub) * zeroExtend(awbGainB);
    Bit#(12) r   = (gr >> 7) > 20'd4095 ? 12'd4095 : truncate(gr >> 7);
    Bit#(12) b   = (gb >> 7) > 20'd4095 ? 12'd4095 : truncate(gb >> 7);
    p <= RgbPixel { r: r, g: sub, b: b, sof: sof, eol: eol };
    v <= True;
  endmethod

  method Bool canEnq = !v;
  method Bool outValid = v;
  method RgbPixel firstOut = p;
  method Action deqOut if (v);
    v <= False;
  endmethod
endmodule
endpackage
