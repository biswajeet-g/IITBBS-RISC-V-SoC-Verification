`ifndef SOC_BASE_VSEQ_SV
`define SOC_BASE_VSEQ_SV

class soc_base_vseq extends uvm_sequence;
  `uvm_object_utils(soc_base_vseq)
  `uvm_declare_p_sequencer(soc_vseqr)

  function new(string name = "soc_base_vseq");
    super.new(name);
  endfunction

  virtual task body();
    ahb_base_seq  ahb_seq;
    apb_wr_rd_seq apb_seq;
    gpio_base_seq gpio_seq;
    spi_base_seq  spi_seq;
    uart_base_seq uart_seq;

    `uvm_info("SOC_VSEQ", "=== Starting SoC-level multi-VIP sequence ===", UVM_LOW)

    // 1. AHB-Lite bus/memory sanity traffic
    ahb_seq = ahb_base_seq::type_id::create("ahb_seq");
    ahb_seq.start(p_sequencer.ahb_seqr);

    // 2. APB peripheral register configuration
    apb_seq = apb_wr_rd_seq::type_id::create("apb_seq");
    apb_seq.start(p_sequencer.apb_seqr);

    // 3. Exercise GPIO, SPI, and UART concurrently
    fork
      begin
        gpio_seq = gpio_base_seq::type_id::create("gpio_seq");
        gpio_seq.start(p_sequencer.gpio_seqr);
      end
      begin
        spi_seq = spi_base_seq::type_id::create("spi_seq");
        spi_seq.start(p_sequencer.spi_seqr);
      end
      begin
        uart_seq = uart_base_seq::type_id::create("uart_seq");
        uart_seq.start(p_sequencer.uart_seqr);
      end
    join

    `uvm_info("SOC_VSEQ", "=== Completed SoC-level multi-VIP sequence ===", UVM_LOW)
  endtask
endclass

`endif