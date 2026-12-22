`ifndef GPIO_COVERAGE_SV
`define GPIO_COVERAGE_SV

class gpio_coverage extends uvm_subscriber #(gpio_seq_item);
  `uvm_component_utils(gpio_coverage)

  gpio_seq_item tr;

  covergroup gpio_cg;
    option.per_instance = 1;

    // Boot-mode pins sampled by neumann boot ROM: gpio_i[31:30]
    cp_boot_mode: coverpoint tr.pin_in[31:30] {
      bins sdc_flash_boot = {2'b00};
      bins direct_boot    = {2'b01};
      bins debug_uart_10  = {2'b10};
      bins debug_uart_11  = {2'b11};
    }

    // Input value distribution
    cp_pin_in: coverpoint tr.pin_in {
      bins all_zero = {32'h0000_0000};
      bins all_ones = {32'hFFFF_FFFF};
      bins lsb_high = {[32'h0000_0001:32'h0000_00FF]};
      bins others   = default;
    }

    // Output enable mode
    cp_pin_oe: coverpoint tr.pin_oe {
      bins all_input  = {32'h0000_0000};
      bins all_output = {32'hFFFF_FFFF};
      bins mixed      = default;
    }

    // Interrupt state to PLIC source 3
    cp_irq: coverpoint tr.irq_state {
      bins low  = {1'b0};
      bins high = {1'b1};
    }

    cross_oe_irq: cross cp_pin_oe, cp_irq;
  endgroup

  function new(string name = "gpio_coverage", uvm_component parent = null);
    super.new(name, parent);
    gpio_cg = new();
  endfunction

  function void write(gpio_seq_item t);
    tr = t;
    gpio_cg.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("GPIO_COV", $sformatf("Functional Coverage = %0.2f%%",
              gpio_cg.get_coverage()), UVM_LOW)
  endfunction

endclass : gpio_coverage

`endif