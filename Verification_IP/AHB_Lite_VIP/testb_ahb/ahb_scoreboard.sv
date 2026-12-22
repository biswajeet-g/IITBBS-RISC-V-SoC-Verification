class ahb_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ahb_scoreboard)

    uvm_analysis_imp #(ahb_seq_item, ahb_scoreboard) imp;
    bit [31:0] ref_mem [0:255];
    int pass_cnt = 0;
    int fail_cnt = 0;

    function new(string name = "ahb_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        imp = new("imp", this);
        foreach (ref_mem[i]) ref_mem[i] = 32'd0;
    endfunction

    function void write(ahb_seq_item tr);
        bit [7:0] waddr = tr.addr[9:2];
        bit [1:0] boff  = tr.addr[1:0];

        if (tr.write) begin
            case (tr.size)
                3'b000: begin
                    case (boff)
                        2'b00: ref_mem[waddr][7:0]   = tr.wdata[7:0];
                        2'b01: ref_mem[waddr][15:8]  = tr.wdata[7:0];
                        2'b10: ref_mem[waddr][23:16] = tr.wdata[7:0];
                        2'b11: ref_mem[waddr][31:24] = tr.wdata[7:0];
                    endcase
                end
                3'b001: begin
                    if (boff[1] == 1'b0) ref_mem[waddr][15:0]  = tr.wdata[15:0];
                    else                 ref_mem[waddr][31:16] = tr.wdata[15:0];
                end
                default: ref_mem[waddr] = tr.wdata;
            endcase
            pass_cnt++;
            `uvm_info("SCB", $sformatf("WRITE OK addr=0x%08h size=%0d data=0x%08h", tr.addr, tr.size, tr.wdata), UVM_LOW)
        end else begin
            if (tr.rdata === ref_mem[waddr]) begin
                pass_cnt++;
                `uvm_info("SCB", $sformatf("READ  PASS addr=0x%08h exp=0x%08h got=0x%08h", tr.addr, ref_mem[waddr], tr.rdata), UVM_LOW)
            end else begin
                fail_cnt++;
                `uvm_error("SCB", $sformatf("READ  FAIL addr=0x%08h exp=0x%08h got=0x%08h", tr.addr, ref_mem[waddr], tr.rdata))
            end
        end
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SCB_SUMMARY", $sformatf("AHB-Lite Scoreboard Results: PASS=%0d FAIL=%0d", pass_cnt, fail_cnt), UVM_NONE)
    endfunction
endclass