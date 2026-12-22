`ifndef SPI_SCOREBOARD_SV
`define SPI_SCOREBOARD_SV

class spi_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(spi_scoreboard)

  uvm_analysis_imp #(spi_seq_item, spi_scoreboard) imp;

  int pass_cnt;
  int fail_cnt;

  function new(string name = "spi_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    imp = new("imp", this);
    pass_cnt = 0;
    fail_cnt = 0;
  endfunction

  function void write(spi_seq_item tr);
    if (tr.pslverr) begin
      fail_cnt++;
      `uvm_error("SPI_SCB", $sformatf("PSLVERR asserted on %s", tr.convert2string()))
    end else begin
      pass_cnt++;
      `uvm_info("SPI_SCB", $sformatf("PASS #%0d: %s", pass_cnt, tr.convert2string()), UVM_LOW)
    end
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SPI_SCB", $sformatf("=== SPI SCOREBOARD SUMMARY: PASS=%0d, FAIL=%0d ===",
              pass_cnt, fail_cnt), UVM_NONE)
  endfunction
endclass : spi_scoreboard

`endif