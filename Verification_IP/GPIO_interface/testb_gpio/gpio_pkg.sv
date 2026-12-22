`ifndef GPIO_PKG_SV
`define GPIO_PKG_SV

package gpio_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  parameter int          GPIO_WIDTH     = 32;
  parameter logic [31:0] GPIO_BASE_ADDR = 32'h1006_0000;

  `include "gpio_seq_item.sv"
  `include "gpio_sequencer.sv"
  `include "gpio_driver.sv"
  `include "gpio_monitor.sv"
  `include "gpio_agent.sv"
  `include "gpio_coverage.sv"
  `include "gpio_scoreboard.sv"
  `include "gpio_env.sv"
  `include "gpio_base_seq.sv"
  `include "gpio_base_test.sv"

endpackage : gpio_pkg

`endif