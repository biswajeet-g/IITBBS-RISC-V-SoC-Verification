if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

vlog -sv -timescale 1ns/1ps +incdir+../testb_ahb \
    ../rtl_ahb/ahb_lite_slave.v \
    ../testb_ahb/ahb_if.sv \
    ../testb_ahb/ahb_pkg.sv \
    ../testb_ahb/ahb_uvm_top.sv

vsim -c -voptargs="+acc" work.ahb_uvm_top \
    +UVM_TESTNAME=ahb_base_test \
    -wlf ahb_uvm.wlf \
    -coverage \
    -do "log -r /*; coverage save -onexit ahb_cov.ucdb; run -all; quit -f"