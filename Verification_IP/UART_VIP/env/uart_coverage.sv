class uart_coverage extends uvm_subscriber #(uart_seq_item);
  `uvm_component_utils(uart_coverage)

  uart_seq_item tr;
  real          cov_pct;

  covergroup cg_uart;
    option.per_instance = 1;

    cp_dir: coverpoint tr.dir {
      bins tx = {uart_seq_item::DIR_TX};
      bins rx = {uart_seq_item::DIR_RX};
    }

    cp_data: coverpoint tr.data {
      bins zero     = {8'h00};
      bins all_ones = {8'hFF};
      bins alt_aa   = {8'hAA};
      bins alt_55   = {8'h55};
      bins low      = {[8'h01:8'h3F]};
      bins mid      = {[8'h40:8'hBF]};
      bins high     = {[8'hC0:8'hFE]};
    }

    cp_ferr: coverpoint tr.frame_err_obs {
      bins no_err    = {1'b0};
      bins frame_err = {1'b1};
    }

    cx_dir_data: cross cp_dir, cp_data;
    cx_dir_ferr: cross cp_dir, cp_ferr {
      // TX frames never inject framing errors in this testbench
      ignore_bins tx_ferr = binsof(cp_dir.tx) && binsof(cp_ferr.frame_err);
    }
  endgroup

  function new(string name = "uart_coverage", uvm_component parent = null);
    super.new(name, parent);
    cg_uart = new();
  endfunction

  function void write(uart_seq_item t);
    tr = t;
    cg_uart.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    cov_pct = cg_uart.get_coverage();
    `uvm_info("COV_SUMMARY", $sformatf("Functional coverage: %0.2f%%", cov_pct), UVM_NONE)
  endfunction
endclass