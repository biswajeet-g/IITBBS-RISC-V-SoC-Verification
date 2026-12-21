class uart_base_test extends uvm_test;
  `uvm_component_utils(uart_base_test)

  uart_env env;
  uart_cfg cfg;

  function new(string name = "uart_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = uart_cfg::type_id::create("cfg");
    cfg.clks_per_bit = 16;
    uvm_config_db#(uart_cfg)::set(this, "*", "cfg", cfg);
    env = uart_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    uart_base_seq seq = uart_base_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(env.agt.sqr);
    #1000ns;
    phase.drop_objection(this);
  endtask
endclass