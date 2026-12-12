## fpga_clock.xdc — timing constraints for FPGA characterization (NOT used for the ASIC).
## 1) clk runs at 100 MHz (10 ns). Vivado checks every flip-flop-to-flip-flop path against it.
create_clock -period 10.000 -name clk [get_ports clk]
## 2) The reset pin is asynchronous; it is synchronized inside cordic_chip, so do not time it.
set_false_path -from [get_ports rst_n]
## 3) No board is connected, so there is no real outside device to time the pins against.
##    Exclude pin<->flip-flop paths; WNS then measures the CORDIC logic itself (core f_max).
set_false_path -from [get_ports -filter {DIRECTION == IN && NAME != clk && NAME != rst_n}]
set_false_path -to   [all_outputs]
