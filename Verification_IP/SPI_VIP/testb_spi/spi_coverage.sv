`ifndef SPI_COVERAGE_SV
`define SPI_COVERAGE_SV

class spi_coverage extends uvm_subscriber #(spi_seq_item);
  `uvm_component_utils(spi_coverage)

  spi_seq_item tr;

  covergroup spi_cg;
    cp_pwrite: coverpoint tr.pwrite {
      bins rd = {1'b0};
      bins wr = {1'b1};
    }
    cp_mode: coverpoint {tr.cpol, tr.cpha} {
      bins mode0 = {2'b00};
      bins mode1 = {2'b01};
      bins mode2 = {2'b10};
      bins mode3 = {2'b11};
    }
    cp_clk_div: coverpoint tr.clk_div {
      bins fast = {[8'h01 : 8'h04]};
      bins med  = {[8'h05 : 8'h10]};
      bins slow = {[8'h11 : 8'hFF]};
    }
    cp_tx_data: coverpoint tr.tx_data {
      bins zero = {8'h00};
      bins all1 = {8'hFF};
      bins aa   = {8'hAA};
      bins _55  = {8'h55};
      bins mid  = default;
    }
    cp_cs_n: coverpoint tr.cs_n {
      bins active   = {1'b0};
      bins inactive = {1'b1};
    }
  endgroup

  function new(string name = "spi_coverage", uvm_component parent = null);
    super.new(name, parent);
    spi_cg = new();
  endfunction

  function void write(spi_seq_item t);
    tr = t;
    spi_cg.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SPI_COV", $sformatf("Functional Coverage = %0.2f%%", spi_cg.get_coverage()), UVM_NONE)
  endfunction
endclass : spi_coverage

`endif