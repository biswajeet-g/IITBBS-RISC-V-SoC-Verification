`ifndef GPIO_SEQ_ITEM_SV
`define GPIO_SEQ_ITEM_SV

class gpio_seq_item extends uvm_sequence_item;

  rand logic [31:0] pin_in;      // Value to drive on gpio_i[31:0]
  rand logic [31:0] drive_mask;  // 1 = update pin_in bit, 0 = hold previous value
  rand int unsigned hold_cycles; // Number of clock cycles to hold this input

  // Sampled by monitor
  logic [31:0]      pin_out;
  logic [31:0]      pin_oe;
  logic             irq_state;
  logic             is_boot_cfg;

  // Constraints for sane random stimulus
  constraint c_hold { hold_cycles inside {[1:10]}; }
  constraint c_default_mask { soft drive_mask == 32'hFFFF_FFFF; }

  `uvm_object_utils_begin(gpio_seq_item)
    `uvm_field_int(pin_in,      UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(drive_mask,  UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(hold_cycles, UVM_ALL_ON | UVM_DEC)
    `uvm_field_int(pin_out,     UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(pin_oe,      UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(irq_state,   UVM_ALL_ON | UVM_BIN)
    `uvm_field_int(is_boot_cfg, UVM_ALL_ON | UVM_BIN)
  `uvm_object_utils_end

  function new(string name = "gpio_seq_item");
    super.new(name);
    pin_in      = 32'h0;
    drive_mask  = 32'hFFFF_FFFF;
    hold_cycles = 2;
    pin_out     = 32'h0;
    pin_oe      = 32'h0;
    irq_state   = 1'b0;
    is_boot_cfg = 1'b0;
  endfunction

endclass : gpio_seq_item

`endif