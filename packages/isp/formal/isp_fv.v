module isp_fv(input wire clk, input wire rst_n, input wire enq, input wire deq);
  reg [3:0] credit;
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
  always @(posedge clk) begin f_init <= 1; if (f_init && rst_n) assert(credit <= 4'd8); end
`endif
endmodule
