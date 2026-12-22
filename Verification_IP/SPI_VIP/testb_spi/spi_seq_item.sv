`ifndef SPI_SEQ_ITEM_SV
`define SPI_SEQ_ITEM_SV

class spi_seq_item extends uvm_sequence_item;
  // APB transaction fields
  rand bit        pwrite;
  rand bit [31:0] paddr;
  rand bit [31:0] pwdata;
       bit [31:0] prdata;
       bit        pslverr;

  // SPI config / observed fields
  rand bit        cpol;
  rand bit        cpha;
  rand bit [7:0]  clk_div;
  rand bit [7:0]  tx_data;
       bit [7:0]  rx_data;
       bit        cs_n;

  // Reasonable defaults
  constraint c_clk_div { clk_div inside {[8'h01 : 8'h20]}; }

  `uvm_object_utils_begin(spi_seq_item)
    `uvm_field_int(pwrite,  UVM_ALL_ON)
    `uvm_field_int(paddr,   UVM_ALL_ON)
    `uvm_field_int(pwdata,  UVM_ALL_ON)
    `uvm_field_int(prdata,  UVM_ALL_ON)
    `uvm_field_int(pslverr, UVM_ALL_ON)
    `uvm_field_int(cpol,    UVM_ALL_ON)
    `uvm_field_int(cpha,    UVM_ALL_ON)
    `uvm_field_int(clk_div, UVM_ALL_ON)
    `uvm_field_int(tx_data, UVM_ALL_ON)
    `uvm_field_int(rx_data, UVM_ALL_ON)
    `uvm_field_int(cs_n,    UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "spi_seq_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("pwrite=%0b addr=0x%08h wdata=0x%08h rdata=0x%08h mode={%0b,%0b} tx=0x%02h rx=0x%02h",
                     pwrite, paddr, pwdata, prdata, cpol, cpha, tx_data, rx_data);
  endfunction
endclass : spi_seq_item

`endif