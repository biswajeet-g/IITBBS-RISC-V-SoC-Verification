`timescale 1ns/1ps

package spi_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "spi_seq_item.sv"
  `include "spi_sequencer.sv"
  `include "spi_driver.sv"
  `include "spi_monitor.sv"
  `include "spi_agent.sv"
  `include "spi_scoreboard.sv"
  `include "spi_coverage.sv"
  `include "spi_env.sv"
  `include "spi_base_seq.sv"
  `include "spi_base_test.sv"
endpackage : spi_pkg