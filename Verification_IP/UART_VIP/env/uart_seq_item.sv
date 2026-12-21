class uart_seq_item extends uvm_sequence_item;
  typedef enum bit { DIR_TX = 1'b0, DIR_RX = 1'b1 } dir_e;

  rand dir_e     dir;
  rand bit [7:0] data;
  rand bit       inject_frame_err;
  bit            frame_err_obs;

  constraint c_no_err_default {
    soft inject_frame_err == 1'b0;
  }

  `uvm_object_utils_begin(uart_seq_item)
    `uvm_field_enum(dir_e, dir,             UVM_ALL_ON)
    `uvm_field_int(data,                    UVM_ALL_ON)
    `uvm_field_int(inject_frame_err,        UVM_ALL_ON)
    `uvm_field_int(frame_err_obs,           UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "uart_seq_item");
    super.new(name);
  endfunction
endclass