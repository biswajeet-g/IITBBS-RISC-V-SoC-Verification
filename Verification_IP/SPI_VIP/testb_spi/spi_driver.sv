`ifndef SPI_DRIVER_SV
`define SPI_DRIVER_SV

class spi_driver extends uvm_driver #(spi_seq_item);
  `uvm_component_utils(spi_driver)

  virtual spi_if vif;

  function new(string name = "spi_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual spi_if)::get(this, "", "vif", vif)) begin
      `uvm_fatal("NOVIF", "virtual interface 'vif' not set for spi_driver")
    end
  endfunction

  task run_phase(uvm_phase phase);
    spi_seq_item req;

    // Idle APB bus
    vif.psel    <= 1'b0;
    vif.penable <= 1'b0;
    vif.pwrite  <= 1'b0;
    vif.paddr   <= 32'h0;
    vif.pwdata  <= 32'h0;

    // Wait for reset release
    @(posedge vif.presetn);
    @(posedge vif.pclk);

    forever begin
      seq_item_port.get_next_item(req);
      drive_apb(req);
      seq_item_port.item_done();
    end
  endtask

  task drive_apb(spi_seq_item req);
    // Setup phase
    @(posedge vif.pclk);
    vif.psel    <= 1'b1;
    vif.penable <= 1'b0;
    vif.pwrite  <= req.pwrite;
    vif.paddr   <= req.paddr;
    vif.pwdata  <= req.pwrite ? req.pwdata : 32'h0;

    // Access phase
    @(posedge vif.pclk);
    vif.penable <= 1'b1;

    // Wait for pready (handles zero-wait or wait-state slaves)
    @(posedge vif.pclk);
    while (!vif.pready) @(posedge vif.pclk);

    if (!req.pwrite) begin
      req.prdata = vif.prdata;
    end
    req.pslverr = vif.pslverr;

    // Return to idle
    vif.psel    <= 1'b0;
    vif.penable <= 1'b0;

    `uvm_info("SPI_DRV", req.convert2string(), UVM_MEDIUM)
  endtask
endclass : spi_driver

`endif