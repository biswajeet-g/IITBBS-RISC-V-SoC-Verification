`ifndef SOC_DEFINES_SVH
`define SOC_DEFINES_SVH

// AHB Address Windows
parameter logic [31:0] BOOT_ROM_BASE = 32'h0000_1000;
parameter logic [31:0] BOOT_ROM_END  = 32'h0000_1FFF;
parameter logic [31:0] BOOT_VEC_ADDR = 32'h0000_1080;

parameter logic [31:0] IRAM_BASE     = 32'h8000_0000; // 16 kB physical (64 kB window)
parameter logic [31:0] IRAM_END      = 32'h8000_FFFF;
parameter logic [31:0] APP_ENTRY     = 32'h8000_0080;

parameter logic [31:0] DRAM_BASE     = 32'h8001_0000; // 8 kB physical (64 kB window)
parameter logic [31:0] DRAM_END      = 32'h8001_FFFF;
parameter logic [31:0] DRAM_DATA     = 32'h8001_0040;
parameter logic [31:0] STACK_TOP     = 32'h8001_2000;

// Boot Mailbox & Status Registers in D-RAM
parameter logic [31:0] SIG_STATUS_ADDR  = 32'h8001_0000;
parameter logic [31:0] BOOT_MAILBOX     = 32'h8001_0004;
parameter logic [31:0] BOOT_STATUS_ADDR = 32'h8001_000C;

parameter logic [31:0] BOOT_LOADING = 32'hB007_0000;
parameter logic [31:0] BOOT_OK      = 32'hB007_00AA;

// APB Peripheral Windows & PSEL Mapping
parameter logic [31:0] GPIO_BASE  = 32'h1006_0000; // PSEL 0, word-only
parameter logic [31:0] CLINT_BASE = 32'h0200_0000; // PSEL 1, msip +0x0, mtimecmp +0x4000, mtime +0xBFF8
parameter logic [31:0] PLIC_BASE  = 32'h0C00_0000; // PSEL 2, word-only (GPIO 3, SPI 6, SDC 9, UART 10)
parameter logic [31:0] UART_BASE  = 32'h1000_0000; // PSEL 3, byte-only (8 B window: 0x1000_0000 - 0x1000_0007)
parameter logic [31:0] SPI_BASE   = 32'h1004_0000; // PSEL 4, word-only (general SPI)
parameter logic [31:0] SDC_BASE   = 32'h0001_3000; // PSEL 5, word-only (boot SPI flash on CS0)

`endif