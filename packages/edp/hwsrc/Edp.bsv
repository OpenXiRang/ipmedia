package Edp;

interface EdpIfc;
  method Action   setTuSize(Bit#(7) validSym, Bit#(7) tuTotal);
  method Bit#(7)  tuValid;
  method Bool     auxTimedOut;
  method Action   auxStep(Bool active, Bool rsp);
endinterface

module mkEdp(EdpIfc);
  Reg#(Bit#(7)) vSym <- mkReg(32);
  Reg#(Bit#(7)) tot  <- mkReg(64);
  Reg#(Bit#(8)) tout <- mkReg(0);
  Reg#(Bool)    tErr <- mkReg(False);

  method Action setTuSize(Bit#(7) validSym, Bit#(7) tuTotal);
    tot  <= (tuTotal == 0) ? 7'd64 : tuTotal;
    vSym <= (validSym <= ((tuTotal == 0) ? 7'd64 : tuTotal)) ? validSym : ((tuTotal == 0) ? 7'd64 : tuTotal);
  endmethod
  method Bit#(7) tuValid = vSym;
  method Bool auxTimedOut = tErr;
  method Action auxStep(Bool active, Bool rsp);
    if (!active || rsp) begin tout <= 0; tErr <= False; end
    else if (tout == 8'hFF) tErr <= True;
    else tout <= tout + 1;
  endmethod
endmodule
import RegIf::*;

typedef struct { Bit#(0) none; } EdpCfg;

interface EdpNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkEdpNode#(EdpCfg cfg)(EdpNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  EdpIfc core <- mkEdp;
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
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = zeroExtend(core.tuValid);
          8'h04: rd = zeroExtend(pack(core.auxTimedOut));
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule
endpackage

