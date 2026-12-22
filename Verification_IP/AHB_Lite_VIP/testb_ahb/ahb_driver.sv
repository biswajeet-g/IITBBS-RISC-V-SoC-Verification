class ahb_driver extends uvm_driver #(ahb_seq_item);
    `uvm_component_utils(ahb_driver)

    virtual ahb_if vif;

    function new(string name = "ahb_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual ahb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Virtual interface not set for ahb_driver")
    endfunction

    task run_phase(uvm_phase phase);
        ahb_seq_item req;
        // Initialize bus to IDLE
        vif.hsel   <= 1'b0;
        vif.haddr  <= 32'd0;
        vif.htrans <= 2'b00;
        vif.hwrite <= 1'b0;
        vif.hsize  <= 3'b010;
        vif.hburst <= 3'b000;
        vif.hwdata <= 32'd0;

        wait (vif.hresetn === 1'b1);
        @(posedge vif.hclk);

        forever begin
            seq_item_port.get_next_item(req);
            drive_transfer(req);
            seq_item_port.item_done();
        end
    endtask

    task drive_transfer(ahb_seq_item tr);
        // Address Phase
        @(vif.drv_cb);
        vif.drv_cb.hsel   <= 1'b1;
        vif.drv_cb.haddr  <= tr.addr;
        vif.drv_cb.htrans <= tr.trans;
        vif.drv_cb.hwrite <= tr.write;
        vif.drv_cb.hsize  <= tr.size;
        vif.drv_cb.hburst <= tr.burst;

        // Wait for slave ready to accept address
        do begin
            @(vif.drv_cb);
        end while (!vif.drv_cb.hready);

        // Data Phase (and return control signals to IDLE for single transfer)
        vif.drv_cb.hsel   <= 1'b0;
        vif.drv_cb.htrans <= 2'b00;
        if (tr.write) begin
            vif.drv_cb.hwdata <= tr.wdata;
        end

        // Wait for data phase completion
        do begin
            @(vif.drv_cb);
        end while (!vif.drv_cb.hready);

        if (!tr.write) begin
            tr.rdata = vif.drv_cb.hrdata;
        end
        tr.resp = vif.drv_cb.hresp;
    endtask
endclass