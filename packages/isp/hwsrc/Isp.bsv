package Isp;

import Vector::*;
import RegIf::*;

typedef struct { Bit#(12) r; Bit#(12) g; Bit#(12) b; Bool sof; Bool eol; } RgbPixel deriving (Bits, Eq, FShow);

// Custom post-ISP pipeline stage seam for user-defined tone/edge filters.
interface IspStageIfc;
  method RgbPixel filter(RgbPixel px);
endinterface

module mkIdentityIspStage(IspStageIfc);
  method RgbPixel filter(RgbPixel px) = px;
endmodule

// 3-tap median clamp for horizontal dead-pixel suppression.
function Bit#(12) median3(Bit#(12) a, Bit#(12) b, Bit#(12) c);
  Bool ab = a <= b;
  Bool bc = b <= c;
  Bool ac = a <= c;
  if (ab == bc)      return b;
  else if (ac == bc) return a;
  else               return c;
endfunction

function Bit#(12) clamp12(Bit#(20) v);
  return (v > 20'd4095) ? 12'd4095 : truncate(v);
endfunction

// 16-entry piecewise gamma LUT approximation (default gamma ~ 1/2.2 curve).
function Bit#(12) gammaLut(Bit#(12) x);
  Bit#(4) idx = x[11:8];
  Bit#(12) base = case (idx)
    4'd0:  12'd0;
    4'd1:  12'd1164;
    4'd2:  12'd1596;
    4'd3:  12'd1919;
    4'd4:  12'd2187;
    4'd5:  12'd2419;
    4'd6:  12'd2626;
    4'd7:  12'd2815;
    4'd8:  12'd2988;
    4'd9:  12'd3149;
    4'd10: 12'd3300;
    4'd11: 12'd3442;
    4'd12: 12'd3577;
    4'd13: 12'd3706;
    4'd14: 12'd3829;
    4'd15: 12'd3947;
  endcase;
  Bit#(12) nxt = case (idx)
    4'd0:  12'd1164;
    4'd1:  12'd1596;
    4'd2:  12'd1919;
    4'd3:  12'd2187;
    4'd4:  12'd2419;
    4'd5:  12'd2626;
    4'd6:  12'd2815;
    4'd7:  12'd2988;
    4'd8:  12'd3149;
    4'd9:  12'd3300;
    4'd10: 12'd3442;
    4'd11: 12'd3577;
    4'd12: 12'd3706;
    4'd13: 12'd3829;
    4'd14: 12'd3947;
    4'd15: 12'd4095;
  endcase;
  Bit#(20) diff = zeroExtend(nxt - base) * zeroExtend(x[7:0]);
  return clamp12(zeroExtend(base) + (diff >> 8));
endfunction

interface IspIfc;
  method Action   enqRaw(Bit#(12) px, Bool sof, Bool eol);
  method Bool     canEnq;
  method Bool     outValid;
  method RgbPixel firstOut;
  method Action   deqOut;
endinterface

interface IspCtrlIfc;
  method Action   enqRaw(Bit#(12) px, Bool sof, Bool eol);
  method Bool     canEnq;
  method Bool     outValid;
  method RgbPixel firstOut;
  method Action   deqOut;
  method Action   setBlackLevel(Bit#(12) bl);
  method Action   setAwbGains(Bit#(12) gR, Bit#(12) gG, Bit#(12) gB);
  method Action   setCfg(Bool dpcEn, Bool gammaEn, Bit#(2) bayerPhase);
  method Action   clearStats;
  method Bit#(32) graySumR;
  method Bit#(32) graySumG;
  method Bit#(32) graySumB;
endinterface

// 5-stage streaming Bayer ISP: DPC median -> Black-Level -> Gray-World AWB -> RGGB demosaic -> Gamma LUT + CustomIspStage.
module mkIspCore#(Bit#(12) initBlack, Bit#(12) initGainR, Bit#(12) initGainG, Bit#(12) initGainB, IspStageIfc postStage)(IspCtrlIfc);
  Reg#(Bit#(12)) blackR    <- mkReg(initBlack);
  Reg#(Bit#(12)) gainR     <- mkReg(initGainR);
  Reg#(Bit#(12)) gainG     <- mkReg(initGainG);
  Reg#(Bit#(12)) gainB     <- mkReg(initGainB);
  Reg#(Bool)     dpcEnR    <- mkReg(True);
  Reg#(Bool)     gammaEnR  <- mkReg(True);
  Reg#(Bit#(2))  phaseR    <- mkReg(0); // 0=RGGB,1=GRBG,2=GBRG,3=BGGR
  Reg#(Bit#(1))  colPar    <- mkReg(0);
  Reg#(Bit#(1))  rowPar    <- mkReg(0);
  Reg#(Bit#(12)) prev1     <- mkReg(0);
  Reg#(Bit#(12)) prev2     <- mkReg(0);
  Reg#(Bit#(12)) lastR     <- mkReg(0);
  Reg#(Bit#(12)) lastG     <- mkReg(0);
  Reg#(Bit#(12)) lastB     <- mkReg(0);
  Reg#(Bit#(32)) sumR      <- mkReg(0);
  Reg#(Bit#(32)) sumG      <- mkReg(0);
  Reg#(Bit#(32)) sumB      <- mkReg(0);
  Reg#(Bool)     v         <- mkReg(False);
  Reg#(RgbPixel) outR      <- mkReg(unpack(0));

  method Action enqRaw(Bit#(12) px, Bool sof, Bool eol) if (!v);
    // Stage 1: 3-tap horizontal dead-pixel median
    Bit#(12) s1 = dpcEnR ? median3(prev2, prev1, px) : px;
    prev2 <= prev1;
    prev1 <= px;

    // Stage 2: black-level pedestal subtraction
    Bit#(12) s2 = (s1 > blackR) ? (s1 - blackR) : 12'd0;

    // Stage 3: RGGB phase demosaic interpolation
    Bit#(2) curPos = {rowPar, colPar} ^ phaseR;
    Bit#(12) dR = (curPos == 2'b00) ? s2 : lastR;
    Bit#(12) dG = (curPos == 2'b01 || curPos == 2'b10) ? s2 : lastG;
    Bit#(12) dB = (curPos == 2'b11) ? s2 : lastB;
    if (curPos == 2'b00) begin lastR <= s2; sumR <= sumR + zeroExtend(s2); end
    else if (curPos == 2'b11) begin lastB <= s2; sumB <= sumB + zeroExtend(s2); end
    else begin lastG <= s2; sumG <= sumG + zeroExtend(s2); end

    // Stage 4: UQ4.8 white-balance gain with 12-bit saturation
    Bit#(24) wR = zeroExtend(dR) * zeroExtend(gainR);
    Bit#(24) wG = zeroExtend(dG) * zeroExtend(gainG);
    Bit#(24) wB = zeroExtend(dB) * zeroExtend(gainB);
    Bit#(12) cR = clamp12(truncate(wR >> 8));
    Bit#(12) cG = clamp12(truncate(wG >> 8));
    Bit#(12) cB = clamp12(truncate(wB >> 8));

    // Stage 5: piecewise gamma LUT + pluggable CustomIspStage
    RgbPixel gPx = RgbPixel {
      r: gammaEnR ? gammaLut(cR) : cR,
      g: gammaEnR ? gammaLut(cG) : cG,
      b: gammaEnR ? gammaLut(cB) : cB,
      sof: sof,
      eol: eol
    };
    outR <= postStage.filter(gPx);
    v    <= True;

    if (sof) begin rowPar <= 0; colPar <= 0; end
    else if (eol) begin rowPar <= ~rowPar; colPar <= 0; end
    else colPar <= ~colPar;
  endmethod

  method Bool     canEnq   = !v;
  method Bool     outValid = v;
  method RgbPixel firstOut = outR;
  method Action deqOut if (v);
    v <= False;
  endmethod

  method Action setBlackLevel(Bit#(12) bl); blackR <= bl; endmethod
  method Action setAwbGains(Bit#(12) gR, Bit#(12) gG, Bit#(12) gB);
    gainR <= gR; gainG <= gG; gainB <= gB;
  endmethod
  method Action setCfg(Bool dpcEn, Bool gammaEn, Bit#(2) bayerPhase);
    dpcEnR <= dpcEn; gammaEnR <= gammaEn; phaseR <= bayerPhase;
  endmethod
  method Action clearStats; sumR <= 0; sumG <= 0; sumB <= 0; endmethod
  method Bit#(32) graySumR = sumR;
  method Bit#(32) graySumG = sumG;
  method Bit#(32) graySumB = sumB;
endmodule

module mkIsp#(Bit#(12) blackLevel, Bit#(8) awbGainR, Bit#(8) awbGainB)(IspIfc);
  IspStageIfc idStage <- mkIdentityIspStage;
  IspCtrlIfc core <- mkIspCore(blackLevel, {awbGainR, 4'd0}, 12'h100, {awbGainB, 4'd0}, idStage);
  method Action   enqRaw(Bit#(12) px, Bool sof, Bool eol) = core.enqRaw(px, sof, eol);
  method Bool     canEnq   = core.canEnq;
  method Bool     outValid = core.outValid;
  method RgbPixel firstOut = core.firstOut;
  method Action   deqOut   = core.deqOut;
endmodule

typedef struct { Bit#(0) none; } IspCfg;

interface IspNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkIspNode#(IspCfg cfg)(IspNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  IspStageIfc idStage <- mkIdentityIspStage;
  IspCtrlIfc core <- mkIspCore(12'd64, 12'h100, 12'h100, 12'h100, idStage);
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        case (off)
          8'h00: if (core.canEnq) core.enqRaw(wd[11:0], wd[12] == 1, wd[13] == 1); else err = True;
          8'h04: if (core.outValid) core.deqOut; else err = True;
          8'h08: core.setBlackLevel(wd[11:0]);
          8'h0c: core.setAwbGains({4'd0, wd[7:0]}, {4'd0, wd[15:8]}, {4'd0, wd[23:16]});
          8'h10: core.setCfg(wd[0] == 1, wd[1] == 1, wd[3:2]);
          8'h14: core.clearStats;
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = {30'd0, pack(core.outValid), pack(core.canEnq)};
          8'h04: begin
            RgbPixel px = core.firstOut;
            rd = {6'd0, px.r[11:4], px.g[11:4], px.b[11:4], pack(px.sof), pack(px.eol)};
          end
          8'h14: rd = core.graySumR;
          8'h18: rd = core.graySumG;
          8'h1c: rd = core.graySumB;
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule

endpackage
