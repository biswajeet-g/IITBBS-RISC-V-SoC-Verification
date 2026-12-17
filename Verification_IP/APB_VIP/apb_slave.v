//  APB slave: four 32-bit register
module apb_slave (
    input wire PCLK,
    input wire PRESETn,
    input wire PSELn,
    input wire PENABLE,
    input wire PWRITE,
    input wire[7:0] PADDR,
    input wire[31:0] PWRITE,
    input wire[3:0] PSTRB,
    input wire[31:0] PRDATA,
    input wire PREADY,
    input wire PSLVERR
);

reg [31:0] regs [0:3];
reg waited; 
