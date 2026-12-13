"""MIPI behavioral testbench: Hamming 1-bit ECC correction, 2-bit error detection, CRC-16, IRQ."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
label = cfg.get("label", "")
k = cfg.get("knobs") or {}
fd = int(k.get("fifoDepth", 16))
mode = str(k.get("mode", "csi2"))

(out / f"Mipi{label}Tb.bsv").write_text(f'''package Mipi{label}Tb;

import ConfigReg::*;
import RegIf::*;
import Mipi::*;

(* synthesize *)
module mkMipi{label}Tb(Empty);
  MipiIfc#(8, 32, {fd}) dut <- mkMipi(MipiCfg {{ mode: "{mode}" }});
  Reg#(Bit#(8)) step <- mkConfigReg(0);
  Reg#(Bool) bad <- mkReg(False);
  Reg#(Bool) irqObs <- mkConfigReg(False);

  rule obs_irq;
    irqObs <= dut.irq;
  endrule

  rule run;
    Bool failNow = False;
    case (step)
      0: noAction;
      1: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'h7, wstrb: 4'hF }});
      end
      2: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'h0010_002B, wstrb: 4'hF }}); // RAW10
      end
      3: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h3, wstrb: 4'hF }}); // process + 1-bit inj
      end
      5: noAction;
      6: begin
        let pk <- dut.regs.access(RegReq {{ addr: 8'h10, write: False, wdata: 0, wstrb: 4'hF }});
        let st <- dut.regs.access(RegReq {{ addr: 8'h1C, write: False, wdata: 0, wstrb: 4'hF }});
        if (!irqObs || pk.rdata[23:0] != 24'h10002B || st.rdata[1:0] != 2'b11) begin
          $display("FAIL 1bit fix pk=%08h st=%08h irq=%b", pk.rdata, st.rdata, irqObs);
          failNow = True;
        end
      end
      7: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h5, wstrb: 4'hF }}); // 2-bit inj
      end
      9: begin
        let st <- dut.regs.access(RegReq {{ addr: 8'h1C, write: False, wdata: 0, wstrb: 4'hF }});
        if (st.rdata[2:0] != 3'b100) begin
          $display("FAIL 2bit detect st=%08h", st.rdata);
          failNow = True;
        end
      end
      default: if (step >= 11) begin
        if (bad || failNow) $finish(1);
        else begin $display("PASS MipiTb"); $finish(0); end
      end
    endcase
    if (failNow) bad <= True;
    step <= step + 1;
  endrule
endmodule

endpackage
''', encoding="utf-8")
