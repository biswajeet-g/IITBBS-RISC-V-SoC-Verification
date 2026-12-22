class ahb_env extends uvm_env;
    `uvm_component_utils(ahb_env)

    uvm_sequencer #(ahb_seq_item) sqr;
    ahb_driver                    drv;
    ahb_monitor                   mon;
    ahb_scoreboard                scb;
    ahb_coverage                  cov;

    function new(string name = "ahb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sqr = uvm_sequencer#(ahb_seq_item)::type_id::create("sqr", this);
        drv = ahb_driver::type_id::create("drv", this);
        mon = ahb_monitor::type_id::create("mon", this);
        scb = ahb_scoreboard::type_id::create("scb", this);
        cov = ahb_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
        mon.ap.connect(scb.imp);
        mon.ap.connect(cov.analysis_export);
    endfunction
endclass