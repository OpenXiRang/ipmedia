package Blitter;

import RegIf::*;

function Bit#(8) blendChan(Bit#(8) src, Bit#(8) dst, Bit#(8) alpha);
  Bit#(16) a  = zeroExtend(alpha);
  Bit#(16) ia = 16'd255 - a;
  Bit#(16) s  = zeroExtend(src) * a + zeroExtend(dst) * ia + 16'd128;
  return (s > 16'd65280) ? 8'hFF : truncate(s >> 8);
endfunction

// Porter-Duff SRC_OVER blend for packed ARGB8888 pixels.
function Bit#(32) blendArgb(Bit#(32) src, Bit#(32) dst);
  Bit#(8) a = src[31:24];
  Bit#(8) r = blendChan(src[23:16], dst[23:16], a);
  Bit#(8) g = blendChan(src[15:8],  dst[15:8],  a);
  Bit#(8) b = blendChan(src[7:0],   dst[7:0],   a);
  Bit#(8) outA = a | blendChan(8'hFF, dst[31:24], a);
  return {outA, r, g, b};
endfunction

// Color-space conversion helpers between RGB565 and ARGB8888.
function Bit#(32) rgb565ToArgb8888(Bit#(16) px, Bit#(8) alpha);
  Bit#(8) r = {px[15:11], px[15:13]};
  Bit#(8) g = {px[10:5],  px[10:9]};
  Bit#(8) b = {px[4:0],   px[4:2]};
  return {alpha, r, g, b};
endfunction

function Bit#(16) argb8888ToRgb565(Bit#(32) px);
  return {px[23:19], px[15:10], px[7:3]};
endfunction

// Overflow-free 33-bit framebuffer bounds guard.
function Bool addrInBounds(Bit#(32) base, Bit#(32) size, Bit#(32) addr, Bit#(16) len);
  Bit#(33) endA = zeroExtend(addr) + zeroExtend(len);
  Bit#(33) limA = zeroExtend(base) + zeroExtend(size);
  return (addr >= base) && (endA <= limA);
endfunction

typedef enum {
  BlitFill  = 2'd0,
  BlitCopy  = 2'd1,
  BlitBlend = 2'd2,
  BlitCsc   = 2'd3
} BlitMode deriving (Bits, Eq, FShow);

interface BlitterIfc;
  method Action configure(Bit#(32) base, Bit#(32) span);
  method Bool   checkBurst(Bit#(32) addr, Bit#(16) len);
endinterface

interface BlitterEngineIfc;
  method Action   configure(Bit#(32) base, Bit#(32) span);
  method Action   setRect(Bit#(32) srcAddr, Bit#(32) dstAddr, Bit#(16) width, Bit#(16) height, Bit#(16) stride);
  method Action   setColor(Bit#(32) argb);
  method Action   start(BlitMode mode);
  method Action   step;
  method Bool     busy;
  method Bool     done;
  method Bool     faultIrq;
  method Bit#(32) curDstAddr;
  method Bit#(32) curSrcAddr;
  method Bit#(32) lastPixel;
  method Bool     checkBurst(Bit#(32) addr, Bit#(16) len);
endinterface

module mkBlitterEngine(BlitterEngineIfc);
  Reg#(Bit#(32)) fbBase  <- mkReg(0);
  Reg#(Bit#(32)) fbSpan  <- mkReg(0);
  Reg#(Bit#(32)) srcR    <- mkReg(0);
  Reg#(Bit#(32)) dstR    <- mkReg(0);
  Reg#(Bit#(16)) wR      <- mkReg(0);
  Reg#(Bit#(16)) hR      <- mkReg(0);
  Reg#(Bit#(16)) strideR <- mkReg(0);
  Reg#(Bit#(32)) colR    <- mkReg(0);
  Reg#(BlitMode) modeR   <- mkReg(BlitFill);
  Reg#(Bool)     busyR   <- mkReg(False);
  Reg#(Bool)     doneR   <- mkReg(False);
  Reg#(Bool)     fltR    <- mkReg(False);
  Reg#(Bit#(16)) xR      <- mkReg(0);
  Reg#(Bit#(16)) yR      <- mkReg(0);
  Reg#(Bit#(32)) pixR    <- mkReg(0);

  method Action configure(Bit#(32) base, Bit#(32) span);
    fbBase <= base; fbSpan <= span;
  endmethod

  method Action setRect(Bit#(32) srcAddr, Bit#(32) dstAddr, Bit#(16) width, Bit#(16) height, Bit#(16) stride);
    srcR <= srcAddr; dstR <= dstAddr; wR <= width; hR <= height; strideR <= stride;
  endmethod

  method Action setColor(Bit#(32) argb);
    colR <= argb;
  endmethod

  method Action start(BlitMode mode);
    modeR <= mode;
    Bit#(16) lineBytes = (wR << 2);
    Bool dstOk = addrInBounds(fbBase, fbSpan, dstR, lineBytes);
    Bool srcOk = (mode == BlitFill) || addrInBounds(fbBase, fbSpan, srcR, lineBytes);
    if (wR == 0 || hR == 0) begin
      busyR <= False; doneR <= True; fltR <= False;
    end else if (!dstOk || !srcOk) begin
      busyR <= False; doneR <= False; fltR <= True;
    end else begin
      busyR <= True; doneR <= False; fltR <= False; xR <= 0; yR <= 0;
    end
  endmethod

  method Action step;
    if (busyR) begin
      Bit#(32) px = case (modeR)
        BlitFill:  colR;
        BlitCopy:  colR;
        BlitBlend: blendArgb(colR, pixR);
        BlitCsc:   rgb565ToArgb8888(colR[15:0], colR[31:24]);
      endcase;
      pixR <= px;
      if (xR + 1 >= wR) begin
        xR <= 0;
        if (yR + 1 >= hR) begin
          busyR <= False;
          doneR <= True;
        end else begin
          yR   <= yR + 1;
          dstR <= dstR + zeroExtend(strideR);
          srcR <= srcR + zeroExtend(strideR);
        end
      end else begin
        xR <= xR + 1;
      end
    end
  endmethod

  method Bool     busy       = busyR;
  method Bool     done       = doneR;
  method Bool     faultIrq   = fltR;
  method Bit#(32) curDstAddr = dstR + (zeroExtend(xR) << 2);
  method Bit#(32) curSrcAddr = srcR + (zeroExtend(xR) << 2);
  method Bit#(32) lastPixel  = pixR;
  method Bool     checkBurst(Bit#(32) addr, Bit#(16) len) = addrInBounds(fbBase, fbSpan, addr, len);
endmodule

module mkBlitter(BlitterIfc);
  BlitterEngineIfc eng <- mkBlitterEngine;
  method Action configure(Bit#(32) base, Bit#(32) span) = eng.configure(base, span);
  method Bool   checkBurst(Bit#(32) addr, Bit#(16) len) = eng.checkBurst(addr, len);
endmodule

typedef struct { Bit#(0) none; } BlitterCfg;

interface BlitterNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkBlitterNode#(BlitterCfg cfg)(BlitterNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  BlitterEngineIfc core <- mkBlitterEngine;
  Reg#(Bit#(32)) baseR   <- mkReg(0);
  Reg#(Bit#(32)) spanR   <- mkReg(0);
  Reg#(Bit#(32)) srcR    <- mkReg(0);
  Reg#(Bit#(32)) dstR    <- mkReg(0);
  Reg#(Bit#(32)) dimR    <- mkReg(0);
  Reg#(Bit#(16)) strideR <- mkReg(0);
  Reg#(Bit#(32)) colR    <- mkReg(0);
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
          8'h08: begin srcR <= wd; core.setRect(wd, dstR, dimR[15:0], dimR[31:16], strideR); end
          8'h0c: begin dstR <= wd; core.setRect(srcR, wd, dimR[15:0], dimR[31:16], strideR); end
          8'h10: begin dimR <= wd; core.setRect(srcR, dstR, wd[15:0], wd[31:16], strideR); end
          8'h14: begin strideR <= wd[15:0]; core.setRect(srcR, dstR, dimR[15:0], dimR[31:16], wd[15:0]); end
          8'h18: begin colR <= wd; core.setColor(wd); end
          8'h1c: begin
            if (wd[2] == 1) core.step;
            else core.start(unpack(wd[1:0]));
          end
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = baseR;
          8'h04: rd = spanR;
          8'h08: rd = zeroExtend(pack(core.checkBurst(dstR, 16'd64)));
          8'h0c: rd = zeroExtend(blendChan(dstR[7:0], dstR[15:8], dstR[23:16]));
          8'h18: rd = core.lastPixel;
          8'h1c: rd = {29'd0, pack(core.faultIrq), pack(core.done), pack(core.busy)};
          8'h20: rd = core.curDstAddr;
          8'h24: rd = rgb565ToArgb8888(colR[15:0], colR[31:24]);
          8'h28: rd = zeroExtend(argb8888ToRgb565(colR));
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule

endpackage
