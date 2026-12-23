`ifndef SOC_BASE_VSEQ_SV
`define SOC_BASE_VSEQ_SV

class soc_base_vseq extends uvm_sequence;
  `uvm_object_utils(soc_base_vseq)
  `uvm_declare_p_sequencer(soc_vseqr)

  function new(string name = "soc_base_vseq");
    super.new(name);
  endfunction

  virtual task body();
    ahb_base_seq  ahb_s;
    apb_wr_rd_seq  apb_s;
    gpio_base_seq gpio_s;
    spi_base_seq  spi_s;
    uart_base_seq uart_s;

    `uvm_info("SOC_VSEQ", "=== Starting SoC-level multi-VIP sequence ===", UVM_LOW)

    ahb_s  = ahb_base_seq::type_id::create("ahb_s");
    apb_s  = apb_wr_rd_seq::type_id::create("apb_s");
    gpio_s = gpio_base_seq::type_id::create("gpio_s");
    spi_s  = spi_base_seq::type_id::create("spi_s");
    uart_s = uart_base_seq::type_id::create("uart_s");

    // 1. Run AHB-Lite sequence so ahb_lite_slave is exercised (moves AHB off 0 txns / 0.00%)
    if (p_sequencer.ahb_seqr != null) begin
      ahb_s.start(p_sequencer.ahb_seqr);
    end

    // 2. Run APB write/read sequence + random sequence (hits 0x0C wait state & >0x0C PSLVERR)
    if (p_sequencer.apb_seqr != null) begin
      apb_rand_seq apb_r = apb_rand_seq::type_id::create("apb_r");
      apb_s.start(p_sequencer.apb_seqr);
      apb_r.start(p_sequencer.apb_seqr);
    end

    // 3. Run GPIO, SPI, and UART sequences in parallel
    fork
      if (p_sequencer.gpio_seqr != null) gpio_s.start(p_sequencer.gpio_seqr);
      if (p_sequencer.spi_seqr  != null) spi_s.start(p_sequencer.spi_seqr);
      if (p_sequencer.uart_seqr != null) uart_s.start(p_sequencer.uart_seqr);
    join

    `uvm_info("SOC_VSEQ", "=== Completed SoC-level multi-VIP sequence ===", UVM_LOW)
  endtask

endclass

`endif
