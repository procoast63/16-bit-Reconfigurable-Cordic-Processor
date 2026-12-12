# vivado_pipelined.tcl — builds the Vivado project for the PIPELINED CORDIC processor (for the iterative-vs-pipelined comparison).
# WHAT: Creates 03_fpga_vivado/pipelined/cordic_pipelined.xpr for the Nexys 4 DDR chip (xc7a100tcsg324-1).
#       Design top  = cordic_processor_pipelined (-> 2 x pipelined_cordic.v + cordic_rom.vh)
#       Sim top     = tb_cordic_processor_pipelined (streams vec_processor.txt, 1 op per clock)
#       Constraints = fpga_clock.xdc (100 MHz clock only; I/O pins excluded from timing, see that file)
# WHY : one clean project per design, nothing unreferenced. Iterative has vivado_iterative.tcl.
# RUN : Vivado Tcl Console:  cd E:/cordic_fyp/03_fpga_vivado ; source vivado_pipelined.tcl

set here [file normalize [file dirname [info script]]]
set root [file normalize [file join $here ..]]
set rtl  [file join $root 01_rtl]
set ver  [file join $root 02_verification]

set vec [file join $ver sim_work vec_processor.txt]
if {![file exists $vec]} { error "Missing $vec  -> double-click 02_verification/run_all_sims.bat first" }

create_project cordic_pipelined [file join $here pipelined] -part xc7a100tcsg324-1 -force

# ---- design sources (these become hardware) ----
add_files -norecurse [list \
    [file join $rtl common    cordic_rom.vh] \
    [file join $rtl pipelined pipelined_cordic.v] \
    [file join $rtl pipelined cordic_processor_pipelined.v] ]
set_property file_type {Verilog Header} [get_files cordic_rom.vh]
set_property include_dirs [list [file join $rtl common]] [current_fileset]
set_property top cordic_processor_pipelined [current_fileset]

# ---- simulation sources (never become hardware) ----
add_files -fileset sim_1 -norecurse [list [file join $ver testbenches pipelined tb_cordic_processor_pipelined.v] $vec]
set_property file_type {Data Files} [get_files -of_objects [get_filesets sim_1] vec_processor.txt]
set_property include_dirs [list [file join $rtl common]] [get_filesets sim_1]
set_property top tb_cordic_processor_pipelined [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]

# ---- constraints ----
add_files -fileset constrs_1 -norecurse [file join $here fpga_clock.xdc]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "\nReady: [file join $here pipelined cordic_pipelined.xpr]"
puts "Design top = cordic_processor_pipelined | Simulation top = tb_cordic_processor_pipelined | Constraint = fpga_clock.xdc"
