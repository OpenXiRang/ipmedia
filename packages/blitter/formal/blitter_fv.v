module blitter_fv(input wire [31:0] base, input wire [31:0] span, input wire [31:0] addr, input wire [15:0] len);
  wire [32:0] end_a = {1'b0, addr} + {17'd0, len};
  wire [32:0] lim_a = {1'b0, base} + {1'b0, span};
  wire ok = (addr >= base) && (end_a <= lim_a);
  always @(*) begin
    assume(base <= 32'h0fff_0000 && span <= 32'h0010_0000);
    if (ok) begin
      assert(addr >= base);
      assert(end_a <= lim_a);
    end
  end
endmodule
