class ahb_monitor extends uvm_monitor;
    `uvm_component_utils(ahb_monitor)

    virtual ahb_if vif;
    uvm_analysis_port #(ahb_seq_item) ap;

    function new(string name = "ahb_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual ahb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Virtual interface not set for ahb_monitor")
    endfunction

    task run_phase(uvm_phase phase);
        ahb_seq_item pending_tr;
        bit          has_pending = 1'b0;

        wait (vif.hresetn === 1'b1);

        forever begin
            @(vif.mon_cb);
            if (!vif.hresetn) begin
                has_pending = 1'b0;
                continue;
            end

            // Complete previous transfer's data phase
            if (has_pending && vif.mon_cb.hready) begin
                if (pending_tr.write)
                    pending_tr.wdata = vif.mon_cb.hwdata;
                else
                    pending_tr.rdata = vif.mon_cb.hrdata;
                pending_tr.resp = vif.mon_cb.hresp;
                ap.write(pending_tr);
                has_pending = 1'b0;
            end

            // Sample new address phase
            if (vif.mon_cb.hsel && vif.mon_cb.hready &&
                (vif.mon_cb.htrans == 2'b10 || vif.mon_cb.htrans == 2'b11)) begin
                pending_tr        = ahb_seq_item::type_id::create("pending_tr");
                pending_tr.addr   = vif.mon_cb.haddr;
                pending_tr.write  = vif.mon_cb.hwrite;
                pending_tr.size   = vif.mon_cb.hsize;
                pending_tr.burst  = vif.mon_cb.hburst;
                pending_tr.trans  = vif.mon_cb.htrans;
                has_pending       = 1'b1;
            end
        end
    endtask
endclass