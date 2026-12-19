//==============================================================================
// uart_top.v  -  UART = transmitter + receiver side by side
//
//                 +----------------------- uart_top ----------------------+
//                 |                                                       |
//   tx_valid_i -->|                 +-----------+                         |
//   tx_data_i  -->|---------------->|  uart_tx  |------------------------>|--> uart_tx_o
//   tx_ready_o <--|<----------------|           |                         |
//   tx_done_o  <--|<----------------+-----------+                         |
//                 |                                                       |
//   rx_data_o  <--|<----------------+-----------+                         |
//   rx_valid_o <--|<----------------|  uart_rx  |<------------------------|<-- uart_rx_i
//   rx_frame_  <--|<----------------|           |                         |
//     err_o       |                 +-----------+                         |
//                 +-------------------------------------------------------+
//
// The two halves are completely independent (a UART is "full duplex"):
// you can send and receive at the same time.
//==============================================================================
`timescale 1ns/1ps

module uart_top #(
    parameter integer CLKS_PER_BIT = 868      // 868 -> 115200 baud @ 100 MHz
) (
    input  wire       clk_i,
    input  wire       rst_ni,

    // ---- parallel side, transmit ----
    input  wire       tx_valid_i,
    input  wire [7:0] tx_data_i,
    output wire       tx_ready_o,
    output wire       tx_done_o,

    // ---- parallel side, receive ----
    output wire [7:0] rx_data_o,
    output wire       rx_valid_o,
    output wire       rx_frame_err_o,

    // ---- serial side (the two physical wires) ----
    output wire       uart_tx_o,
    input  wire       uart_rx_i
);

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk_i      (clk_i),
        .rst_ni     (rst_ni),
        .tx_valid_i (tx_valid_i),
        .tx_data_i  (tx_data_i),
        .tx_ready_o (tx_ready_o),
        .tx_o       (uart_tx_o),
        .tx_done_o  (tx_done_o)
    );

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk_i          (clk_i),
        .rst_ni         (rst_ni),
        .rx_i           (uart_rx_i),
        .rx_data_o      (rx_data_o),
        .rx_valid_o     (rx_valid_o),
        .rx_frame_err_o (rx_frame_err_o)
    );

endmodule
