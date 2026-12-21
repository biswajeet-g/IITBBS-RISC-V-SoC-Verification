
vlib work
cat << 'EOF' > run.do
vlib work
vlog -sv +incdir+../testb_apb ..rtl_apb/apb_slave.v ../testb_apb/apb_if.sv ../testb_apb/apb_pkg.sv ../testb_apb/tb_top.sv
vsim -c -voptargs=+acc work.tb_top +UVM_TESTNAME=apb_base_test -do "run -all; quit"
