# ============================================================================
# finish.tcl -- final hold fix + re-verification + GDSII export (run INSIDE Innovus)
# WHAT: removes fillers, fixes the 7 small hold violations (-16 ps) at the fast
#       corner, re-inserts fillers, re-runs DRC/connectivity/antenna/timing,
#       then streams out the merged GDSII (routing + SCL standard-cell layouts).
# WHY : hold violations are real silicon failures at any clock speed, so they
#       must be zero before calling the layout clean. GDS is the final deliverable.
# RUN : at the "innovus 1>" prompt:   source finish.tcl
# ============================================================================
set SCL /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
set ALL_CELLS  [dbGet head.libCells.name]
set FILL_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(feed|fill)}]

puts "\n########## FINISH 1: HOLD FIX ##########\n"
deleteFiller -prefix FILLER
setOptMode -holdTargetSlack 0.03 -setupTargetSlack 0.0 -fixHoldAllowSetupTnsDegrade false
optDesign -postRoute -hold
addFiller -cell $FILL_CELLS -prefix FILLER
ecoRoute

puts "\n########## FINISH 2: RE-VERIFY ##########\n"
verifyConnectivity -type all -report reports_pnr/connectivity_final.rpt
verify_drc -report reports_pnr/drc_final.rpt -limit 1000
verifyProcessAntenna -report reports_pnr/antenna_final.rpt
timeDesign -postRoute       -outDir reports_pnr/signoff_setup
timeDesign -postRoute -hold -outDir reports_pnr/signoff_hold
report_power -outfile reports_pnr/power_final.rpt
summaryReport -noHtml -outfile reports_pnr/summary_final.rpt

puts "\n########## FINISH 3: OUTPUTS + GDS ##########\n"
saveNetlist outputs/cordic_processor_pipelined_pnr.v
saveNetlist -includePowerGround -excludeLeafCell outputs/cordic_processor_pipelined_pnr_pg.v
write_sdf outputs/cordic_processor_pipelined_pnr.sdf
defOut -floorplan -netlist -routing outputs/cordic_processor_pipelined.def
saveDesign saves/07_signoff.enc
streamOut outputs/cordic_processor_pipelined.gds -mapFile gds_layers.map \
          -merge [list $SCL/gds/scl18fs120.gds] \
          -libName CORDIC_LIB -structureName cordic_processor_pipelined -units 1000 -mode ALL

puts "\n================= FINISH DONE ================="
