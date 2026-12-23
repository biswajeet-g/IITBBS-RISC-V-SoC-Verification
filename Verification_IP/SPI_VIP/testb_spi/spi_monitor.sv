`ifndef SPI_MONITOR_SV
`define SPI_MONITOR_SV

class spi_monitor extends uvm_monitor;
  `uvm_component_utils(spi_monitor)

  virtual spi_if vif;
  uvm_analysis_port #(spi_seq_item) ap;

  function new(string name = "spi_monitor", uvm_component parent = null);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual spi_if)::get(this, "", "vif", vif)) begin
      `uvm_fatal("NOVIF", "virtual interface 'vif' not set for spi_monitor")
    end
  endfunction

  task run_phase(uvm_phase phase);
    spi_seq_item tr;
    bit       cur_cpol    = 1'b0;
    bit       cur_cpha    = 1'b0;
    bit [7:0] cur_clk_div = 8'h04;

    @(posedge vif.presetn);
    forever begin
      @(posedge vif.pclk);
      if (vif.psel && vif.penable && vif.pready) begin
        // Track CTRL (0x00) and DIV (0x04) writes so coverage sees active mode/div
        if (vif.pwrite && vif.paddr == 32'h0000_0000) begin
          cur_cpol = vif.pwdata[2];
          cur_cpha = vif.pwdata[1];
        end
        if (vif.pwrite && vif.paddr == 32'h0000_0004) begin
          cur_clk_div = vif.pwdata[7:0];
        end

        tr = spi_seq_item::type_id::create("tr");
        tr.pwrite  = vif.pwrite;
        tr.paddr   = vif.paddr;
        tr.pwdata  = vif.pwdata;
        tr.prdata  = vif.prdata;
        tr.pslverr = vif.pslverr;
        tr.cs_n    = vif.cs_n;
        tr.tx_data = vif.pwdata[7:0];
        tr.rx_data = vif.prdata[7:0];
        tr.cpol    = cur_cpol;
        tr.cpha    = cur_cpha;
        tr.clk_div = cur_clk_div;

        `uvm_info("SPI_MON", $sformatf("Observed: %s", tr.convert2string()), UVM_HIGH)
        ap.write(tr);
      end
    end
  endtask
endclass : spi_monitor

`endif