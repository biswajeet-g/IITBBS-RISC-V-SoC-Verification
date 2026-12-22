class ahb_seq_item extends uvm_sequence_item;
    rand bit [31:0] addr;
    rand bit        write;
    rand bit [31:0] wdata;
    rand bit [2:0]  size;   // 0=byte, 1=halfword, 2=word
    rand bit [2:0]  burst;  // 0=SINGLE, 1=INCR
    rand bit [1:0]  trans;  // 2'b10=NONSEQ, 2'b11=SEQ
         bit [31:0] rdata;
         bit        resp;

    constraint c_addr_range {
        addr inside {[32'h0000_0000 : 32'h0000_03FC]};
    }

    constraint c_size {
        size inside {3'b000, 3'b001, 3'b010};
    }

    constraint c_align {
        (size == 3'b001) -> (addr[0]   == 1'b0);
        (size == 3'b010) -> (addr[1:0] == 2'b00);
    }

    constraint c_trans {
        trans inside {2'b10, 2'b11};
    }

    `uvm_object_utils_begin(ahb_seq_item)
        `uvm_field_int(addr,  UVM_ALL_ON)
        `uvm_field_int(write, UVM_ALL_ON)
        `uvm_field_int(wdata, UVM_ALL_ON)
        `uvm_field_int(size,  UVM_ALL_ON)
        `uvm_field_int(burst, UVM_ALL_ON)
        `uvm_field_int(trans, UVM_ALL_ON)
        `uvm_field_int(rdata, UVM_ALL_ON)
        `uvm_field_int(resp,  UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ahb_seq_item");
        super.new(name);
    endfunction
endclass