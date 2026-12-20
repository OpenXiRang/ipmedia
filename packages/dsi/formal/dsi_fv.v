module dsi_fv(input wire [23:0] d, input wire [4:0] flip_idx);
  function [5:0] ecc(input [23:0] x);
    ecc[0] = x[0]^x[1]^x[2]^x[4]^x[5]^x[7]^x[10]^x[11]^x[13]^x[16]^x[20]^x[21]^x[22]^x[23];
    ecc[1] = x[0]^x[1]^x[3]^x[4]^x[6]^x[8]^x[10]^x[12]^x[14]^x[17]^x[20]^x[21]^x[22]^x[23];
    ecc[2] = x[0]^x[2]^x[3]^x[5]^x[6]^x[9]^x[11]^x[12]^x[15]^x[18]^x[20]^x[21]^x[22];
    ecc[3] = x[1]^x[2]^x[3]^x[7]^x[8]^x[9]^x[13]^x[14]^x[15]^x[19]^x[20]^x[21]^x[23];
    ecc[4] = x[4]^x[5]^x[6]^x[7]^x[8]^x[9]^x[16]^x[17]^x[18]^x[19]^x[20]^x[22]^x[23];
    ecc[5] = x[10]^x[11]^x[12]^x[13]^x[14]^x[15]^x[16]^x[17]^x[18]^x[19]^x[21]^x[22]^x[23];
  endfunction
  wire [23:0] mask = (flip_idx < 5'd24) ? (24'd1 << flip_idx) : 24'd1;
  wire [23:0] bad  = d ^ mask;
  wire [5:0]  s0   = ecc(d) ^ ecc(d);
  wire [5:0]  s1   = ecc(d) ^ ecc(bad);
  always @(*) begin
    assert(s0 == 6'd0);
    // Every single-bit flip across all 24 header bits produces a non-zero syndrome
    assert(s1 != 6'd0);
  end
endmodule
