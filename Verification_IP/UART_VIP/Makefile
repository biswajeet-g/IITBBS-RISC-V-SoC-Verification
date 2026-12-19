# ----------------------------------------------------------------------------
# UART simulation helper.  Run every command from inside the uart/ folder.
#
#   make questa            batch run in QuestaSim
#   make questa_gui        run in QuestaSim with the waveform window
#   make vcs               batch run in Synopsys VCS
#   make verilator         (optional, free tool, Verilator 5.x)
#   make lint              SpyGlass lint
#   make clean
#
# Add  DEFS="+define+REAL_BAUD"  to use CLKS_PER_BIT = 868 (115200 @ 100 MHz)
# Add  DEFS="+define+NO_SVA"     if your tool does not support assertions
# ----------------------------------------------------------------------------
TOP  := uart_tb
RTLF := uart.f
TB   := tb/uart_tb.sv
DEFS ?=

questa:
	vlib work
	vlog -sv -f $(RTLF) $(TB) $(DEFS) -l sim/vlog.log
	vsim -c $(TOP) -do "run -all; quit -f" -l sim/vsim.log

questa_gui:
	vlib work
	vlog -sv -f $(RTLF) $(TB) $(DEFS)
	vsim -voptargs=+acc $(TOP) -do "add wave -r /$(TOP)/*; run -all"

vcs:
	vcs -full64 -sverilog -debug_access+all -f $(RTLF) $(TB) $(DEFS) -o sim/simv -l sim/vcs_compile.log
	./sim/simv -l sim/vcs_run.log

verilator:
	verilator --binary --timing --assert -Wno-fatal --top-module $(TOP) -f $(RTLF) $(TB) $(DEFS) --Mdir sim/obj_dir
	./sim/obj_dir/V$(TOP)

lint:
	spyglass -batch -tcl lint/uart_lint.tcl

clean:
	rm -rf work transcript vsim.wlf modelsim.ini sim/* csrc simv simv.daidir ucli.key *.vcd *.log DVEfiles vc_hdrs.h
