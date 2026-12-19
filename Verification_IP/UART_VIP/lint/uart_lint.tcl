# ----------------------------------------------------------------------------
# SpyGlass lint script for the UART  (run from the uart/ folder)
#
#   spyglass -batch -tcl lint/uart_lint.tcl
#
# The methodology path depends on how SpyGlass is installed in your lab.
# If this line fails, ask your senior / look at the scripts in the neumann repo
# (spyglass-1, spyglass-2, spyglass-3, sgdc_files) for the exact path they use.
# ----------------------------------------------------------------------------
new_project uart_lint -force

read_file -type verilog rtl/uart_tx.v
read_file -type verilog rtl/uart_rx.v
read_file -type verilog rtl/uart_top.v

set_option top uart_top
set_option language_mode mixed

current_methodology $env(SPYGLASS_HOME)/GuideWare/latest/block/rtl_handoff
current_goal lint/lint_rtl -alltext

run_goal
save_project
