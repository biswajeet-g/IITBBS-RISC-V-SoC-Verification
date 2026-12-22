`timescale 1ns/1ps

module gpio_apb #(
  parameter int GPIO_WIDTH = 32
) (
  input  logic                  clk_i,
  input  logic                  rst_ni,

  // APB Slave Interface (word-aligned, base 0x1006_0000)
  input  logic                  psel_i,
  input  logic                  penable_i,
  input  logic                  pwrite_i,
  input  logic [7:0]            paddr_i,
  input  logic [31:0]           pwdata_i,
  output logic [31:0]           prdata_o,
  output logic                  pready_o,

  // External GPIO Pad Interface (matching neumann_soc.sv)
  input  logic [GPIO_WIDTH-1:0] gpio_i,
  output logic [GPIO_WIDTH-1:0] gpio_o,
  output logic [GPIO_WIDTH-1:0] gpio_oe_o,

  // Interrupt output to PLIC (source 3 in neumann SoC)
  output logic                  gpio_irq_o
);

  // Register offsets (word-aligned)
  localparam logic [7:0] ADDR_INPUT_VAL  = 8'h00; // RO: Synchronized input pin values
  localparam logic [7:0] ADDR_INPUT_EN   = 8'h04; // RW: Input enable mask
  localparam logic [7:0] ADDR_OUTPUT_EN  = 8'h08; // RW: Output enable mask (1 = output)
  localparam logic [7:0] ADDR_OUTPUT_VAL = 8'h0C; // RW: Output data value
  localparam logic [7:0] ADDR_RISE_IE    = 8'h18; // RW: Rising-edge interrupt enable
  localparam logic [7:0] ADDR_RISE_IP    = 8'h1C; // RW1C: Rising-edge interrupt pending
  localparam logic [7:0] ADDR_FALL_IE    = 8'h20; // RW: Falling-edge interrupt enable
  localparam logic [7:0] ADDR_FALL_IP    = 8'h24; // RW1C: Falling-edge interrupt pending
  localparam logic [7:0] ADDR_HIGH_IE    = 8'h28; // RW: High-level interrupt enable
  localparam logic [7:0] ADDR_HIGH_IP    = 8'h2C; // RW1C: High-level interrupt pending
  localparam logic [7:0] ADDR_LOW_IE     = 8'h30; // RW: Low-level interrupt enable
  localparam logic [7:0] ADDR_LOW_IP     = 8'h34; // RW1C: Low-level interrupt pending

  // Internal registers
  logic [GPIO_WIDTH-1:0] input_en_q;
  logic [GPIO_WIDTH-1:0] output_en_q;
  logic [GPIO_WIDTH-1:0] output_val_q;

  logic [GPIO_WIDTH-1:0] rise_ie_q, rise_ip_q;
  logic [GPIO_WIDTH-1:0] fall_ie_q, fall_ip_q;
  logic [GPIO_WIDTH-1:0] high_ie_q, high_ip_q;
  logic [GPIO_WIDTH-1:0] low_ie_q,  low_ip_q;

  // 2-flop synchronizer + previous state for edge detection
  logic [GPIO_WIDTH-1:0] gpio_sync1_q, gpio_sync2_q, gpio_prev_q;
  logic [GPIO_WIDTH-1:0] gpio_in_masked;
  logic [GPIO_WIDTH-1:0] rise_edge, fall_edge;

  logic apb_wr_en;
  logic apb_rd_en;

  assign apb_wr_en = psel_i && penable_i && pwrite_i;
  assign apb_rd_en = psel_i && !pwrite_i;
  assign pready_o  = 1'b1; // Zero wait-state APB slave

  // 1. Two-flop input synchronizer
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      gpio_sync1_q <= '0;
      gpio_sync2_q <= '0;
      gpio_prev_q  <= '0;
    end else begin
      gpio_sync1_q <= gpio_i;
      gpio_sync2_q <= gpio_sync1_q;
      gpio_prev_q  <= gpio_sync2_q;
    end
  end

  assign gpio_in_masked = gpio_sync2_q & input_en_q;
  assign rise_edge      = (~gpio_prev_q) & gpio_sync2_q & input_en_q;
  assign fall_edge      = gpio_prev_q & (~gpio_sync2_q) & input_en_q;

  // 2. Output assignments
  assign gpio_o    = output_val_q;
  assign gpio_oe_o = output_en_q;

  // 3. APB Register Writes & Interrupt Pending Logic (Write-1-to-Clear)
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      input_en_q   <= '0;
      output_en_q  <= '0;
      output_val_q <= '0;
      rise_ie_q    <= '0;
      fall_ie_q    <= '0;
      high_ie_q    <= '0;
      low_ie_q     <= '0;
      rise_ip_q    <= '0;
      fall_ip_q    <= '0;
      high_ip_q    <= '0;
      low_ip_q     <= '0;
    end else begin
      // Update pending registers on hardware events
      rise_ip_q <= rise_ip_q | rise_edge;
      fall_ip_q <= fall_ip_q | fall_edge;
      high_ip_q <= high_ip_q | gpio_in_masked;
      low_ip_q  <= low_ip_q  | ((~gpio_sync2_q) & input_en_q);

      if (apb_wr_en) begin
        case (paddr_i)
          ADDR_INPUT_EN:   input_en_q   <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_OUTPUT_EN:  output_en_q  <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_OUTPUT_VAL: output_val_q <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_RISE_IE:    rise_ie_q    <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_FALL_IE:    fall_ie_q    <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_HIGH_IE:    high_ie_q    <= pwdata_i[GPIO_WIDTH-1:0];
          ADDR_LOW_IE:     low_ie_q     <= pwdata_i[GPIO_WIDTH-1:0];
          // Write-1-to-Clear (RW1C) for interrupt pending flags
          ADDR_RISE_IP:    rise_ip_q    <= (rise_ip_q | rise_edge) & ~pwdata_i[GPIO_WIDTH-1:0];
          ADDR_FALL_IP:    fall_ip_q    <= (fall_ip_q | fall_edge) & ~pwdata_i[GPIO_WIDTH-1:0];
          ADDR_HIGH_IP:    high_ip_q    <= (high_ip_q | gpio_in_masked) & ~pwdata_i[GPIO_WIDTH-1:0];
          ADDR_LOW_IP:     low_ip_q     <= (low_ip_q  | ((~gpio_sync2_q) & input_en_q)) & ~pwdata_i[GPIO_WIDTH-1:0];
          default: ;
        endcase
      end
    end
  end

  // 4. APB Register Reads
  always_comb begin
    prdata_o = 32'h0;
    if (apb_rd_en) begin
      case (paddr_i)
        ADDR_INPUT_VAL:  prdata_o = {{(32-GPIO_WIDTH){1'b0}}, gpio_in_masked};
        ADDR_INPUT_EN:   prdata_o = {{(32-GPIO_WIDTH){1'b0}}, input_en_q};
        ADDR_OUTPUT_EN:  prdata_o = {{(32-GPIO_WIDTH){1'b0}}, output_en_q};
        ADDR_OUTPUT_VAL: prdata_o = {{(32-GPIO_WIDTH){1'b0}}, output_val_q};
        ADDR_RISE_IE:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, rise_ie_q};
        ADDR_RISE_IP:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, rise_ip_q};
        ADDR_FALL_IE:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, fall_ie_q};
        ADDR_FALL_IP:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, fall_ip_q};
        ADDR_HIGH_IE:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, high_ie_q};
        ADDR_HIGH_IP:    prdata_o = {{(32-GPIO_WIDTH){1'b0}}, high_ip_q};
        ADDR_LOW_IE:     prdata_o = {{(32-GPIO_WIDTH){1'b0}}, low_ie_q};
        ADDR_LOW_IP:     prdata_o = {{(32-GPIO_WIDTH){1'b0}}, low_ip_q};
        default:         prdata_o = 32'h0;
      endcase
    end
  end

  // 5. Combined interrupt line to PLIC
  assign gpio_irq_o = |( (rise_ip_q & rise_ie_q) |
                         (fall_ip_q & fall_ie_q) |
                         (high_ip_q & high_ie_q) |
                         (low_ip_q  & low_ie_q) );

endmodule : gpio_apb