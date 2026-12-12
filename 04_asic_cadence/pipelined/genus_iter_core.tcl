# ============================================================================
# genus_iter_core.tcl -- synthesize the ITERATIVE processor core only (no chip wrapper)
# WHAT: same libs/SDC/effort as the pipelined run, top = cordic_processor, so the
#       iterative-vs-pipelined comparison is core vs core (the cordic_chip wrapper
#       adds I/O registers + reset sync that the pipelined top does not have).
# WHY : fair comparison table. Reads the iterative flat file from ~/cordic_pd.
# RUN : (csh) cd ~/cordic_pd_pipe ; genus -files genus_iter_core.tcl -log logs/genus_itercore
# ============================================================================
set SCL   /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
file mkdir reports_itercore logs
set_db init_lib_search_path [list $SCL/liberty/lib_flow_ss $SCL/lef]
read_libs $SCL/liberty/lib_flow_ss/tsl18fs120_scl_ss.lib
read_physical -lef [list $SCL/lef/scl18fs120_tech.lef $SCL/lef/scl18fs120_std.lef]
read_hdl ../cordic_pd/cordic_chip_flat.v
elaborate cordic_processor
read_sdc cordic.sdc
set_db syn_generic_effort medium
set_db syn_map_effort     medium
set_db syn_opt_effort     medium
syn_generic
syn_map
syn_opt
report_area   > reports_itercore/area.rpt
report_timing > reports_itercore/timing.rpt
report_power  > reports_itercore/power.rpt
report_qor    > reports_itercore/qor.rpt
puts "\n================= ITER CORE DONE ================="
report_qor
exit
