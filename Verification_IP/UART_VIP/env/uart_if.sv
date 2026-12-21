`timescale 1ns/1ps
interface uart_if (input logic clk_i, input logic rst_ni);
  // Parallel TX
  logic       tx_valid_i;
  logic [7:0] tx_data_i;
  logic       tx_ready_o;
  logic       tx_done_o;

  // Parallel RX
  logic [7:0] rx_data_o;
  logic       rx_valid_o;
  logic       rx_frame_err_o;

  // Serial wires
  logic       uart_tx_o;
  logic       uart_rx_i;
endinterface