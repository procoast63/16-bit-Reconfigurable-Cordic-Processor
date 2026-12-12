# ============================================================================
# hold_eco.tcl -- targeted ECO hold fix for the pipelined design (run in open Innovus)
# WHAT: finds every hold-violating endpoint, and (only if that path has >1 ns setup
#       slack to spare) inserts an SCL delay cell right before its D pin. Repeats up
#       to 4 rounds until hold is clean, then fillers, re-route, re-verify, GDS.
# WHY : CTS useful-skew clocked engine B ~0.64 ns later than engine A; optDesign's
#       hold fixer refused to touch the A->B boundary nets, so we fix them directly.
# RUN : at the innovus prompt (design already loaded by hold_fix.tcl): source hold_eco.tcl
# ============================================================================
set SCL /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
set ALL_CELLS  [dbGet head.libCells.name]
set FILL_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(feed|fill)}]
set DLY_CELL   dl02d1

deleteFiller -prefix FILLER
setEcoMode -refinePlace true -updateTiming true -honorDontUse false -honorDontTouch false -batchMode true
setAnalysisMode -analysisType onChipVariation

for {set round 1} {$round <= 4} {incr round} {
  timeDesign -postRoute -hold -outDir reports_pnr/eco_round$round
  set coll [report_timing -early -max_paths 500 -max_slack 0 -collection]
  set eps {}
  foreach_in_collection tp $coll {
    lappend eps [get_object_name [get_property $tp capturing_point]]
  }
  set eps [lsort -unique $eps]
  puts "\n########## ECO ROUND $round : [llength $eps] hold-violating endpoints ##########\n"
  if {[llength $eps] == 0} { break }
  set added 0
  foreach ep $eps {
    set sp [report_timing -late -to $ep -collection]
    set ss [get_property $sp slack]
    if {$ss > 1.0} {
      if {![catch {ecoAddRepeater -term $ep -cell $DLY_CELL} err]} { incr added } \
      else { puts "  skip $ep : $err" }
    } else { puts "  skip $ep : setup slack only $ss ns" }
  }
  setEcoMode -batchMode false
  setEcoMode -batchMode true
  puts ">> round $round inserted $added delay cells"
  if {$added == 0} { break }
}
setEcoMode -batchMode false
refinePlace
ecoRoute

puts "\n########## ECO: FILLERS + RE-VERIFY ##########\n"
addFiller -cell $FILL_CELLS -prefix FILLER
ecoRoute
verifyConnectivity -type all -report reports_pnr/connectivity_final.rpt
verify_drc -report reports_pnr/drc_final.rpt -limit 1000
verifyProcessAntenna -report reports_pnr/antenna_final.rpt
timeDesign -postRoute       -outDir reports_pnr/signoff_setup
timeDesign -postRoute -hold -outDir reports_pnr/signoff_hold
report_power -outfile reports_pnr/power_final.rpt
summaryReport -noHtml -outfile reports_pnr/summary_final.rpt
reportGateCount -outfile reports_pnr/gate_count_final.rpt

puts "\n########## ECO: OUTPUTS + GDS ##########\n"
saveNetlist outputs/cordic_processor_pipelined_pnr.v
saveNetlist -includePowerGround -excludeLeafCell outputs/cordic_processor_pipelined_pnr_pg.v
write_sdf outputs/cordic_processor_pipelined_pnr.sdf
defOut -floorplan -netlist -routing outputs/cordic_processor_pipelined.def
saveDesign saves/07_signoff.enc
streamOut outputs/cordic_processor_pipelined.gds -mapFile gds_layers.map \
          -merge [list $SCL/gds/scl18fs120.gds] \
          -libName CORDIC_LIB -structureName cordic_processor_pipelined -units 1000 -mode ALL
puts "\n================= HOLD ECO DONE ================="
