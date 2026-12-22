`ifndef GPIO_SCOREBOARD_SV
`define GPIO_SCOREBOARD_SV

class gpio_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(gpio_scoreboard)

  uvm_analysis_imp #(gpio_seq_item, gpio_scoreboard) imp;

  int pass_cnt;
  int fail_cnt;

  function new(string name = "gpio_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    imp      = new("imp", this);
    pass_cnt = 0;
    fail_cnt = 0;
  endfunction

  function void write(gpio_seq_item tr);
    // Basic X/Z sanity check on DUT-driven outputs
    if ($isunknown(tr.pin_out) || $isunknown(tr.pin_oe) || $isunknown(tr.irq_state)) begin
      fail_cnt++;
      `uvm_error("GPIO_SCB", $sformatf("Unknown (X/Z) detected! out=0x%08h oe=0x%08h irq=%b",
                 tr.pin_out, tr.pin_oe, tr.irq_state))
    end else begin
      pass_cnt++;
      `uvm_info("GPIO_SCB", $sformatf("PASS #%0d | in=0x%08h out=0x%08h oe=0x%08h irq=%b",
                pass_cnt, tr.pin_in, tr.pin_out, tr.pin_oe, tr.irq_state), UVM_HIGH)
    end
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("GPIO_SCB", $sformatf("=== SCOREBOARD SUMMARY: PASS=%0d, FAIL=%0d ===",
              pass_cnt, fail_cnt), UVM_LOW)
  endfunction

endclass : gpio_scoreboard

`endif