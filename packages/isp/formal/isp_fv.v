module isp_fv(
  input wire clk, input wire rst_n,
  input wire enq, input wire deq,
  input wire [11:0] a, input wire [11:0] b, input wire [11:0] c,
  input wire [11:0] bl, input wire [11:0] gain
);
  reg [3:0] credit;
  wire [11:0] med = ((a <= b) == (b <= c)) ? b : (((a <= c) == (b <= c)) ? a : c);
  wire [11:0] sub = (med > bl) ? (med - bl) : 12'd0;
  wire [23:0] prod = sub * gain;
  wire [11:0] clamped = (prod[23:8] > 16'd4095) ? 12'd4095 : prod[19:8];
  always @(posedge clk) begin
    if (!rst_n) credit <= 4'd8;
    else begin
      case ({enq && credit > 0, deq && credit < 4'd8})
        2'b10: credit <= credit - 4'd1;
        2'b01: credit <= credit + 4'd1;
        default: credit <= credit;
      endcase
    end
  end
`ifdef FORMAL
  reg f_init = 0;
  always @(*) begin if (!f_init) assume(!rst_n); else assume(rst_n); end
  always @(posedge clk) begin
    f_init <= 1;
    if (f_init && rst_n) begin
      assert(credit <= 4'd8);
      // Median always lies within [min(a,b,c), max(a,b,c)]
      assert((med >= a && med >= b) || (med >= b && med >= c) || (med >= a && med >= c));
      assert((med <= a && med <= b) || (med <= b && med <= c) || (med <= a && med <= c));
      assert(sub <= med);
      assert(clamped <= 12'd4095);
    end
  end
`endif
endmodule
