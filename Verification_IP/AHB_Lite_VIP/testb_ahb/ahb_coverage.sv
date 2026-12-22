class ahb_coverage extends uvm_subscriber #(ahb_seq_item);
    `uvm_component_utils(ahb_coverage)

    ahb_seq_item tr;

    covergroup ahb_cg;
        cp_write : coverpoint tr.write {
            bins read  = {0};
            bins write = {1};
        }
        cp_size : coverpoint tr.size {
            bins byte_sz = {3'b000};
            bins half_sz = {3'b001};
            bins word_sz = {3'b010};
        }
        cp_trans : coverpoint tr.trans {
            bins nonseq = {2'b10};
            bins seq    = {2'b11};
        }
        cp_burst : coverpoint tr.burst {
            bins single = {3'b000};
            bins incr   = {3'b001};
        }
        cp_addr : coverpoint tr.addr[9:2] {
            bins low_region  = {[0:63]};
            bins mid_region  = {[64:191]};
            bins high_region = {[192:255]};
        }
        cx_rw_size : cross cp_write, cp_size;
    endgroup

    function new(string name = "ahb_coverage", uvm_component parent = null);
        super.new(name, parent);
        ahb_cg = new();
    endfunction

    function void write(ahb_seq_item t);
        tr = t;
        ahb_cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("COV", $sformatf("AHB-Lite Functional Coverage: %0.2f%%", ahb_cg.get_coverage()), UVM_NONE)
    endfunction
endclass