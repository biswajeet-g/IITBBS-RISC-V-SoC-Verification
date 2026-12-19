class apb_seq_item extends uvm_sequence_item;
  // 'rand' means the simulator picks random values when .randomize() is called
  rand bit [31:0] addr;
  rand bit [31:0] data;
  rand bit        write;   // 1 = Write, 0 = Read

  // Filled by monitor during read/completion
  bit [31:0] rdata;
  bit        slverr;

  // Constraint: keep addresses 4-byte aligned and inside a small register map
  constraint c_addr {
    addr[1:0] == 2'b00;
    addr inside {[32'h00:32'h1C]};
  }

  // Register fields with UVM factory (enables print, copy, compare)
  `uvm_object_utils_begin(apb_seq_item)
    `uvm_field_int(addr,   UVM_ALL_ON)
    `uvm_field_int(data,   UVM_ALL_ON)
    `uvm_field_int(write,  UVM_ALL_ON)
    `uvm_field_int(rdata,  UVM_ALL_ON)
    `uvm_field_int(slverr, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "apb_seq_item");
    super.new(name);
  endfunction
endclasss