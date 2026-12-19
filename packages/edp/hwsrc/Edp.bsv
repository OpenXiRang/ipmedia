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
endpackage
