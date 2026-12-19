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
import RegIf::*;

typedef struct { Bit#(0) none; } IspCfg;

interface IspNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkIspNode#(IspCfg cfg)(IspNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  IspIfc core <- mkIsp(12'd64, 8'd128, 8'd128);
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        if (off == 8'h00 && core.canEnq)
          core.enqRaw(wd[11:0], wd[12] == 1, wd[13] == 1);
        else if (off == 8'h04 && core.outValid)
          core.deqOut;
        else
          err = True;
      end else begin
        if (off == 8'h00)
          rd = {30'd0, pack(core.outValid), pack(core.canEnq)};
        else if (off == 8'h04) begin
          RgbPixel px = core.firstOut;
          rd = {6'd0, px.r[11:4], px.g[11:4], px.b[11:4], pack(px.sof), pack(px.eol)};
        end else
          err = True;
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule
endpackage

