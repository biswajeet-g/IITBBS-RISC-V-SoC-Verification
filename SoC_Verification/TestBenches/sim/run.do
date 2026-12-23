# Clean and recreate work library
if {[file exists work]} {
    vdel -lib work -all
}
vlib work

# Adjust this relative path if your Verification_IP folder sits elsewhere
set VIP_ROOT "../../../Verification_IP"

# 1. Compile all interfaces first
vlog -sv \
    +incdir+$VIP_ROOT/APB_VIP/testb_apb \
    +incdir+$VIP_ROOT/AHB_Lite_VIP/testb_ahb \
    +incdir+$VIP_ROOT/GPIO_interface/testb_gpio \
    +incdir+$VIP_ROOT/SPI_VIP/testb_spi \
    +incdir+$VIP_ROOT/UART_VIP/env \
    $VIP_ROOT/APB_VIP/testb_apb/apb_if.sv \
    $VIP_ROOT/AHB_Lite_VIP/testb_ahb/ahb_if.sv \
    $VIP_ROOT/GPIO_interface/testb_gpio/gpio_if.sv \
    $VIP_ROOT/SPI_VIP/testb_spi/spi_if.sv \
    $VIP_ROOT/UART_VIP/env/uart_if.sv

# 2. Compile VIP packages
vlog -sv +incdir+$VIP_ROOT/APB_VIP/testb_apb         $VIP_ROOT/APB_VIP/testb_apb/apb_pkg.sv
vlog -sv +incdir+$VIP_ROOT/AHB_Lite_VIP/testb_ahb    $VIP_ROOT/AHB_Lite_VIP/testb_ahb/ahb_pkg.sv
vlog -sv +incdir+$VIP_ROOT/GPIO_interface/testb_gpio $VIP_ROOT/GPIO_interface/testb_gpio/gpio_pkg.sv
vlog -sv +incdir+$VIP_ROOT/SPI_VIP/testb_spi         $VIP_ROOT/SPI_VIP/testb_spi/spi_pkg.sv
vlog -sv +incdir+$VIP_ROOT/UART_VIP/env +incdir+$VIP_ROOT/UART_VIP/tests \
    $VIP_ROOT/UART_VIP/env/uart_pkg.sv

# 3. Compile all 5 standalone peripheral RTL blocks WITH SystemVerilog & code coverage
vlog -sv +cover=bcesft \
    $VIP_ROOT/AHB_Lite_VIP/rtl_ahb/ahb_lite_slave.v \
    $VIP_ROOT/APB_VIP/rtl_apb/apb_slave.v \
    $VIP_ROOT/GPIO_interface/rtl_gpio/gpio_apb.v \
    $VIP_ROOT/SPI_VIP/rtl_spi/spi_top.v \
    $VIP_ROOT/UART_VIP/rtl/uart_rx.v \
    $VIP_ROOT/UART_VIP/rtl/uart_tx.v \
    $VIP_ROOT/UART_VIP/rtl/uart_top.v

# 4. Compile SoC-level package and top testbench
vlog -sv +incdir+../../SoC_level +incdir+$VIP_ROOT/UART_VIP/tests ../../SoC_level/soc_pkg.sv
vlog -sv ../tb_soc_top.sv

# 5. Run Simulation with coverage enabled
vsim -c -coverage -voptargs=+acc work.tb_soc_top \
    -wlf soc_uvm.wlf \
    -do "log -r /*; run -all; coverage save -onexit ../../Coverage/soc_cov.ucdb; quit -f"