# ============================================================================
# cordic.sdc  --  timing constraints for cordic_chip (iterative CORDIC, 16-bit)
# WHAT: defines the clock, I/O timing budget and load/drive for synthesis+PnR.
# WHY : without an SDC the tools have no timing target -> no meaningful slack.
# Units: ns and pF (SCL 180nm fs120 liberty units).
# Target: 100 MHz (10 ns) at the SS (slow) corner -- safe first pass.
# ============================================================================
set CLK_PERIOD 10.0

create_clock -name clk -period $CLK_PERIOD [get_ports clk]
set_clock_uncertainty 0.3  [get_clocks clk]
set_clock_transition  0.2  [get_clocks clk]

# Inputs/outputs: give 30% of the period to the outside world
set IN_PORTS [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_input_delay  [expr 0.3*$CLK_PERIOD] -clock clk $IN_PORTS
set_output_delay [expr 0.3*$CLK_PERIOD] -clock clk [all_outputs]

# Async reset goes through the 2-flop synchronizer inside cordic_chip
set_false_path -from [get_ports rst_n]

# Electrical environment
set_input_transition 0.2 [all_inputs]
set_load 0.05 [all_outputs]
