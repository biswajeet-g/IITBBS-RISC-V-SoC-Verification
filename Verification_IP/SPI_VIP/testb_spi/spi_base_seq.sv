`ifndef SPI_BASE_SEQ_SV
`define SPI_BASE_SEQ_SV

class spi_base_seq extends uvm_sequence #(spi_seq_item);
  `uvm_object_utils(spi_base_seq)

  // Placeholder APB register offsets (adjust to your DUT map)
  localparam bit [31:0] ADDR_CTRL = 32'h0000_0000;
  localparam bit [31:0] ADDR_DIV  = 32'h0000_0004;
  localparam bit [31:0] ADDR_TX   = 32'h0000_0008;
  localparam bit [31:0] ADDR_RX   = 32'h0000_000C;

  function new(string name = "spi_base_seq");
    super.new(name);
  endfunction

  task body();
    spi_seq_item req;
    bit [7:0] test_bytes[4] = '{8'h00, 8'h55, 8'hAA, 8'hFF};
    bit [7:0] div_vals[3]   = '{8'h02, 8'h10, 8'h40}; // fast, med, slow

    // 1. Sweep all 4 SPI modes (CPOL, CPHA) via CTRL register
    for (int m = 0; m < 4; m++) begin
      req = spi_seq_item::type_id::create($sformatf("cfg_ctrl_m%0d", m));
      start_item(req);
      req.pwrite = 1'b1;
      req.paddr  = ADDR_CTRL;
      req.cpol   = m[1];
      req.cpha   = m[0];
      req.pwdata = {29'h0, m[1], m[0], 1'b1}; // {cpol, cpha, enable}
      finish_item(req);
    end

    // 2. Sweep fast / medium / slow clock dividers via DIV register
    foreach (div_vals[d]) begin
      req = spi_seq_item::type_id::create($sformatf("cfg_div_%0d", d));
      start_item(req);
      req.pwrite  = 1'b1;
      req.paddr   = ADDR_DIV;
      req.pwdata  = {24'h0, div_vals[d]};
      req.clk_div = div_vals[d];
      finish_item(req);
    end

    // 3. Write & read back test bytes
    foreach (test_bytes[i]) begin
      // Write TX
      req = spi_seq_item::type_id::create($sformatf("tx_%0d", i));
      start_item(req);
      req.pwrite  = 1'b1;
      req.paddr   = ADDR_TX;
      req.pwdata  = {24'h0, test_bytes[i]};
      req.tx_data = test_bytes[i];
      finish_item(req);

      // Read RX
      req = spi_seq_item::type_id::create($sformatf("rx_%0d", i));
      start_item(req);
      req.pwrite  = 1'b0;
      req.paddr   = ADDR_RX;
      finish_item(req);
    end
  endtask
endclass : spi_base_seq

`endif