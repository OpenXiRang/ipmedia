module edp_fv(input wire clk, input wire rst_n, input wire wr, input wire [6:0] vs, input wire [6:0] tt);
  reg [6:0] v_sym, tot;
  wire [6:0] eff_tot = (tt == 0) ? 7'd64 : tt;
  wire [6:0] eff_vs  = (vs <= eff_tot) ? vs : eff_tot;
  always @(posedge clk) begin
    if (!rst_n) begin v_sym <= 7'd32; tot <= 7'd64; end
    else if (wr) begin tot <= eff_tot; v_sym <= eff_vs; end
  end
`ifdef FORMAL
  reg f_init = 0;
  always @(*) begin if (!f_init) assume(!rst_n); else assume(rst_n); end
  always @(posedge clk) begin f_init <= 1; if (f_init && rst_n) assert(v_sym <= tot); end
`endif
endmodule
