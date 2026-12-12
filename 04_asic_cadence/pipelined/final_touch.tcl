# ============================================================================
# final_touch.tcl -- last setup/hold balancing pass for the pipelined layout
# WHAT: (1) post-route SETUP fix (cell sizing) without degrading hold,
#       (2) post-route HOLD fix without degrading setup, (3) small targeted delay-cell
#       ECO for any leftover hold endpoints with >2 ns setup slack, (4) final setup
#       touch-up, then fillers, re-verify, GDS.
# WHY : hold_eco.tcl fixed 81/83 hold paths but legalising the new cells nudged
#       5 setup paths (-81 ps). This converges both to >= 0.
# RUN : at the innovus prompt (design loaded):  source final_touch.tcl
# ============================================================================
set SCL /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
set ALL_CELLS  [dbGet head.libCells.name]
set FILL_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(feed|fill)}]
setAnalysisMode -analysisType onChipVariation
deleteFiller -prefix FILLER

puts "\n########## TOUCH 1: SETUP FIX ##########\n"
setOptMode -setupTargetSlack 0.02 -holdTargetSlack 0.02 -fixHoldAllowSetupTnsDegrade false
optDesign -postRoute
puts "\n########## TOUCH 2: HOLD FIX (setup protected) ##########\n"
optDesign -postRoute -hold

puts "\n########## TOUCH 3: LEFTOVER HOLD ECO ##########\n"
setEcoMode -refinePlace true -updateTiming true -honorDontUse false -honorDontTouch false
set coll [report_timing -early -max_paths 100 -max_slack 0 -collection]
set eps {}
foreach_in_collection tp $coll { lappend eps [get_object_name [get_property $tp capturing_point]] }
set eps [lsort -unique $eps]
puts "Leftover hold endpoints: $eps"
foreach ep $eps {
  set ss [get_property [report_timing -late -to $ep -collection] slack]
  if {$ss > 2.0} { catch {ecoAddRepeater -term $ep -cell dl01d1} ; puts "  delay cell -> $ep (setup slack $ss)" } \
  else { puts "  skip $ep (setup slack $ss)" }
}
ecoRoute

puts "\n########## TOUCH 4: FINAL SETUP TOUCH-UP ##########\n"
optDesign -postRoute -incr

puts "\n########## TOUCH 5: FILLERS + RE-VERIFY ##########\n"
addFiller -cell $FILL_CELLS -prefix FILLER
ecoRoute
verifyConnectivity -type all -report reports_pnr/connectivity_final.rpt
verify_drc -report reports_pnr/drc_final.rpt -limit 1000
verifyProcessAntenna -report reports_pnr/antenna_final.rpt
timeDesign -postRoute       -outDir reports_pnr/signoff_setup
timeDesign -postRoute -hold -outDir reports_pnr/signoff_hold
report_timing -late  -max_paths 3 > reports_pnr/setup_worst_final.rpt
report_timing -early -max_paths 3 > reports_pnr/hold_worst_final.rpt
report_power -outfile reports_pnr/power_final.rpt
summaryReport -noHtml -outfile reports_pnr/summary_final.rpt
reportGateCount -outfile reports_pnr/gate_count_final.rpt

puts "\n########## TOUCH 6: OUTPUTS + GDS ##########\n"
saveNetlist outputs/cordic_processor_pipelined_pnr.v
saveNetlist -includePowerGround -excludeLeafCell outputs/cordic_processor_pipelined_pnr_pg.v
write_sdf outputs/cordic_processor_pipelined_pnr.sdf
defOut -floorplan -netlist -routing outputs/cordic_processor_pipelined.def
saveDesign saves/07_signoff.enc
streamOut outputs/cordic_processor_pipelined.gds -mapFile gds_layers.map \
          -merge [list $SCL/gds/scl18fs120.gds] \
          -libName CORDIC_LIB -structureName cordic_processor_pipelined -units 1000 -mode ALL
puts "\n================= FINAL TOUCH DONE ================="
