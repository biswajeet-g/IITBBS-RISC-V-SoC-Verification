# Clear old library
if {[file exists work]} {
    vdel -lib work -all
}
vlib work

# Compile Interface, Package, and Top (add ../rtl_gpio/gpio_apb.sv when ready)
vlog -sv +cover=bcesft +incdir+../testb_gpio \
    ../rtl_gpio/gpio_apb.sv \
    ../testb_gpio/gpio_if.sv \
    ../testb_gpio/gpio_pkg.sv \
    ../testb_gpio/gpio_uvm_top.sv
    
# Simulate with coverage and WLF waveform logging
vsim -c -coverage -voptargs="+acc" gpio_uvm_top \
    +UVM_TESTNAME=gpio_base_test \
    -wlf gpio_uvm.wlf \
    -do "log -r /*; run -all; coverage save gpio_cov.ucdb; quit -f"

# Generate text coverage summary
vcover report -summary gpio_cov.ucdb