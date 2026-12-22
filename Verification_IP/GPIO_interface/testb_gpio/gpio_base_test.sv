`ifndef GPIO_BASE_TEST_SV
`define GPIO_BASE_TEST_SV

class gpio_base_test extends uvm_test;
  `uvm_component_utils(gpio_base_test)

  gpio_env env;

  function new(string name = "gpio_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = gpio_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    gpio_base_seq seq;
    phase.raise_objection(this);

    seq = gpio_base_seq::type_id::create("seq");
    seq.start(env.agt.sqr);

    #50ns;
    phase.drop_objection(this);
  endtask

endclass : gpio_base_test

`endif