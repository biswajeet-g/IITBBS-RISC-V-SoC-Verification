`ifndef GPIO_AGENT_SV
`define GPIO_AGENT_SV

class gpio_agent extends uvm_agent;
  `uvm_component_utils(gpio_agent)

  gpio_sequencer                     sqr;
  gpio_driver                        drv;
  gpio_monitor                       mon;
  uvm_analysis_port #(gpio_seq_item) ap;

  function new(string name = "gpio_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = gpio_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin
      sqr = gpio_sequencer::type_id::create("sqr", this);
      drv = gpio_driver::type_id::create("drv", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ap = mon.ap;
    if (get_is_active() == UVM_ACTIVE) begin
      drv.seq_item_port.connect(sqr.seq_item_export);
    end
  endfunction

endclass : gpio_agent

`endif