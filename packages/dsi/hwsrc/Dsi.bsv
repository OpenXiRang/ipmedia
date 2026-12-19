package Dsi;

function Bit#(6) dsiHeaderEcc(Bit#(24) d);
  Bit#(1) p0 = d[0]^d[1]^d[2]^d[4]^d[5]^d[7]^d[10]^d[11]^d[13]^d[16]^d[20]^d[21]^d[22]^d[23];
  Bit#(1) p1 = d[0]^d[1]^d[3]^d[4]^d[6]^d[8]^d[10]^d[12]^d[14]^d[17]^d[20]^d[21]^d[22]^d[23];
  Bit#(1) p2 = d[0]^d[2]^d[3]^d[5]^d[6]^d[9]^d[11]^d[12]^d[15]^d[18]^d[20]^d[21]^d[22];
  Bit#(1) p3 = d[1]^d[2]^d[3]^d[7]^d[8]^d[9]^d[13]^d[14]^d[15]^d[19]^d[20]^d[21]^d[23];
  Bit#(1) p4 = d[4]^d[5]^d[6]^d[7]^d[8]^d[9]^d[16]^d[17]^d[18]^d[19]^d[20]^d[22]^d[23];
  Bit#(1) p5 = d[10]^d[11]^d[12]^d[13]^d[14]^d[15]^d[16]^d[17]^d[18]^d[19]^d[21]^d[22]^d[23];
  return {p5, p4, p3, p2, p1, p0};
endfunction

interface DsiIfc;
  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload);
endinterface

module mkDsi(DsiIfc);
  method Bit#(32) buildShortPkt(Bit#(6) dt, Bit#(2) vc, Bit#(16) payload);
    Bit#(24) hdr = {payload, vc, dt};
    return {2'b00, dsiHeaderEcc(hdr), hdr};
  endmethod
endmodule
endpackage
