`timescale 1ns/1ps
module uart_uvm_top;
  import uvm_pkg::*;
  import uart_pkg::*;
  `include "uvm_macros.svh"
  `include "uvm_macros.svh"
  `include "uart_base_seq.sv"
  `include "uart_base_test.sv"

  logic clk_i;
  logic rst_ni;

  initial begin
    clk_i = 1'b0;
    forever #5 clk_i = ~clk_i; // 100 MHz
  end

  initial begin
    rst_ni = 1'b0;
    repeat (5) @(posedge clk_i);
    rst_ni = 1'b1;
  end

  uart_if vif (.clk_i(clk_i), .rst_ni(rst_ni));

  uart_top #(.CLKS_PER_BIT(16)) dut (
    .clk_i          (clk_i),
    .rst_ni         (rst_ni),
    .tx_valid_i     (vif.tx_valid_i),
    .tx_data_i      (vif.tx_data_i),
    .tx_ready_o     (vif.tx_ready_o),
    .tx_done_o      (vif.tx_done_o),
    .rx_data_o      (vif.rx_data_o),
    .rx_valid_o     (vif.rx_valid_o),
    .rx_frame_err_o (vif.rx_frame_err_o),
    .uart_tx_o      (vif.uart_tx_o),
    .uart_rx_i      (vif.uart_rx_i)
  );

  initial begin
    uvm_config_db#(virtual uart_if)::set(null, "*", "vif", vif);
    run_test("uart_base_test");
  end
endmodule