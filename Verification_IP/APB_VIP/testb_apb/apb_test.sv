class apb_base_test extends uvm_test;
  `uvm_component_utils(apb_base_test)
  apb_env env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = apb_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    apb_wr_rd_seq seq = apb_wr_rd_seq::type_id::create("seq");
    phase.raise_objection(this); // Keep simulation running
    seq.start(env.agt.sqr);
    #20;
    phase.drop_objection(this);  // End simulation
  endtask
endclass

class apb_random_test extends uvm_test;
  `uvm_component_utils(apb_random_test)
  apb_env env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = apb_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    apb_rand_seq seq = apb_rand_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(env.agt.sqr);
    #20;
    phase.drop_objection(this);
  endtask
endclass