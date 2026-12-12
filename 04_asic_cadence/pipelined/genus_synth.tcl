# ============================================================================
# genus_synth.tcl  --  Genus 20.1 synthesis of the PIPELINED CORDIC processor, SCL 180nm (fs120, 6M1L)
# WHAT: reads cordic_pipelined_flat.v, maps it to SCL standard cells under cordic.sdc,
#       writes the gate-level netlist + SDC for Innovus, and saves all reports.
# WHY : step 1 of RTL-to-GDS. Netlist is what Innovus places and routes.
# RUN : (csh)  source ~/CADENCE/cshrc ; cd ~/cordic_pd_pipe ; genus -files genus_synth.tcl -log logs/genus
# ============================================================================
set SCL   /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
set LIB_SS $SCL/liberty/lib_flow_ss/tsl18fs120_scl_ss.lib
set LEF_TECH $SCL/lef/scl18fs120_tech.lef
set LEF_STD  $SCL/lef/scl18fs120_std.lef
set TOP cordic_processor_pipelined

file mkdir reports outputs logs

# ---- libraries (setup/worst corner) -------------------------------------
set_db init_lib_search_path [list $SCL/liberty/lib_flow_ss $SCL/lef]
read_libs $LIB_SS
read_physical -lef [list $LEF_TECH $LEF_STD]

# ---- design ---------------------------------------------------------------
read_hdl -sv cordic_pipelined_flat.v   ;# -sv: localparams inside generate loops
elaborate $TOP
check_design -unresolved > reports/check_design.rpt
read_sdc cordic.sdc
check_timing_intent      > reports/check_timing.rpt

# ---- synthesis ------------------------------------------------------------
set_db syn_generic_effort medium
set_db syn_map_effort     medium
set_db syn_opt_effort     medium
syn_generic
syn_map
syn_opt

# ---- reports --------------------------------------------------------------
report_area             > reports/area.rpt
report_gates            > reports/gates.rpt
report_timing -max_paths 10 > reports/timing.rpt
report_power            > reports/power.rpt
report_qor              > reports/qor.rpt

# ---- outputs for Innovus --------------------------------------------------
write_hdl > outputs/cordic_processor_pipelined_netlist.v
write_sdc > outputs/cordic_processor_pipelined.sdc
write_sdf -timescale ns > outputs/cordic_processor_pipelined.sdf

puts "\n================= GENUS DONE ================="
puts "Reports in reports/, netlist in outputs/"
report_qor
