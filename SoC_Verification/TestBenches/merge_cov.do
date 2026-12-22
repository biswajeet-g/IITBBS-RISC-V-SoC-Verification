vcover merge merged_soc.ucdb \
    soc_cov.ucdb \
    ../../Verification_IP/AHB_Lite_VIP/sim/ahb_cov.ucdb \
    ../../Verification_IP/APB_VIP/sim1/apb_uvm.ucdb \
    ../../Verification_IP/GPIO_interface/sim/gpio_cov.ucdb \
    ../../Verification_IP/SPI_VIP/sim/spi_cov.ucdb \
    ../../Verification_IP/UART_VIP/sim/uart_uvm.ucdb

vcover report -html -htmldir merged_cov_html merged_soc.ucdb