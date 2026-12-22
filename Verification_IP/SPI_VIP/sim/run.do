# Clean previous work
if {[file exists work]} {
    vdel -lib work -all
}
vlib work

# Compile RTL + UVM TB
vlog -sv +acc +incdir+../testb_spi \
    ../rtl_spi/spi_top.v \
    ../testb_spi/spi_if.sv \
    ../testb_spi/spi_pkg.sv \
    ../testb_spi/spi_uvm_top.sv

# Simulate with coverage and waveform logging
vsim -c -coverage -voptargs=+acc work.spi_uvm_top \
    -wlf spi_uvm.wlf \
    -do "log -r /*; run -all; coverage save -onexit spi_cov.ucdb; quit -f"

# Generate HTML coverage report (safe check so vcover-7 doesn't trip)
if {[file exists spi_cov.ucdb]} {
    vcover report -html -output cov_html spi_cov.ucdb
}