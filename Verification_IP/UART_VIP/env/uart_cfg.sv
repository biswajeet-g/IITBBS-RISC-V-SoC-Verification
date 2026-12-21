class uart_cfg extends uvm_object;
  `uvm_object_utils(uart_cfg)

  int unsigned clks_per_bit = 16; // Matches tb/uart_tb.sv

  function new(string name = "uart_cfg");
    super.new(name);
  endfunction
endclass