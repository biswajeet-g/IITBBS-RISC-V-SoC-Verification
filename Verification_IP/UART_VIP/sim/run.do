if {[file exists work]} { vdel -all }
vlib work
vlog -sv -cover bcest \
  ../rtl/uart_tx.v \
  ../rtl/uart_rx.v \
  ../rtl/uart_top.v \
  +incdir+../env +incdir+../tests \
  ../env/uart_if.sv \
  ../env/uart_pkg.sv \
  ../tests/uart_uvm_top.sv
vsim -c -coverage -voptargs=+acc -wlf uart_uvm.wlf work.uart_uvm_top +UVM_TESTNAME=uart_base_test \
-do "log -r /*; coverage save -onexit uart_uvm.ucdb; run -all; quit -f"
vcover report -html -output cov_uvm_html uart_uvm.ucdb
