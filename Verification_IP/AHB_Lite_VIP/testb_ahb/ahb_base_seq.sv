class ahb_base_seq extends uvm_sequence #(ahb_seq_item);
    `uvm_object_utils(ahb_base_seq)

    function new(string name = "ahb_base_seq");
        super.new(name);
    endfunction

    task do_transfer(bit [31:0] addr, bit wr, bit [31:0] wdata, bit [2:0] sz, bit [1:0] tr_type = 2'b10);
        ahb_seq_item req = ahb_seq_item::type_id::create("req");
        start_item(req);
        req.addr  = addr;
        req.write = wr;
        req.wdata = wdata;
        req.size  = sz;
        req.burst = 3'b000;
        req.trans = tr_type;
        finish_item(req);
    endtask

    task body();
        // 1. Word write/read back
        do_transfer(32'h0000_0004, 1'b1, 32'hCAFE_BABE, 3'b010, 2'b10);
        do_transfer(32'h0000_0004, 1'b0, 32'h0000_0000, 3'b010, 2'b10);

        // 2. Halfword & byte checks
        do_transfer(32'h0000_0010, 1'b1, 32'h0000_1234, 3'b001, 2'b10);
        do_transfer(32'h0000_0012, 1'b1, 32'h0000_5678, 3'b001, 2'b11);
        do_transfer(32'h0000_0010, 1'b0, 32'h0000_0000, 3'b010, 2'b10);

        do_transfer(32'h0000_0020, 1'b1, 32'h0000_00AA, 3'b000, 2'b10);
        do_transfer(32'h0000_0020, 1'b0, 32'h0000_0000, 3'b010, 2'b10);

        // 3. Random write/read pairs across regions
        repeat (10) begin
            ahb_seq_item wr_req = ahb_seq_item::type_id::create("wr_req");
            start_item(wr_req);
            assert(wr_req.randomize() with { write == 1'b1; });
            finish_item(wr_req);

            do_transfer({wr_req.addr[31:2], 2'b00}, 1'b0, 32'd0, 3'b010, 2'b10);
        end
    endtask
endclass