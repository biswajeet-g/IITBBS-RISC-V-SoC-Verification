`ifndef SOC_PKG_SV
`define SOC_PKG_SV

package soc_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Import all 5 VIP packages
  import apb_pkg::*;
  import ahb_pkg::*;
  import gpio_pkg::*;
  import spi_pkg::*;
  import uart_pkg::*;


  // Include SoC-level UVM components in dependency order
  `include "uart_base_seq.sv"

  `include "soc_vseqr.sv"
  `include "soc_defines.svh"
  `include "soc_scoreboard.sv"
  `include "soc_env.sv"
  `include "soc_base_vseq.sv"
  `include "soc_base_test.sv"
endpackage

`endif