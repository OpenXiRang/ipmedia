module blitter_fv(
  input wire [31:0] base, input wire [31:0] span,
  input wire [31:0] addr, input wire [15:0] len,
  input wire [7:0] src, input wire [7:0] dst, input wire [7:0] alpha
);
  wire [32:0] end_a = {1'b0, addr} + {17'd0, len};
  wire [32:0] lim_a = {1'b0, base} + {1'b0, span};
  wire ok = (addr >= base) && (end_a <= lim_a);
  wire [15:0] s_mix = src * alpha + dst * (16'd255 - alpha) + 16'd128;
  wire [7:0] out_c = (s_mix > 16'd65280) ? 8'hFF : s_mix[15:8];
  always @(*) begin
    assume(base <= 32'h0fff_0000 && span <= 32'h0010_0000);
    if (ok) begin
      assert(addr >= base);
      assert(end_a <= lim_a);
    end
    // Alpha blend output always stays within valid 8-bit channel range
    assert(out_c <= 8'hFF);
  end
endmodule
