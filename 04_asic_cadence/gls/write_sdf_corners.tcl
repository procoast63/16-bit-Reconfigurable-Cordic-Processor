# ============================================================================
# write_sdf_corners.tcl -- export post-layout delays for BOTH corners (Innovus)
# WHAT: reopens the signed-off iterative chip and writes one SDF per analysis view:
#       SS (setup view, slow) and FF (hold view, fast), plus a fresh netlist.
# WHY : the SDF written earlier holds only SS delays; gate-level simulation must be
#       run at both corners to show setup (slow) AND hold (fast) behaviour.
# RUN : cd ~/cordic_pd ; innovus -no_gui -init gls/write_sdf_corners.tcl -log logs/sdf
# ============================================================================
restoreDesign saves/07_signoff.enc.dat cordic_chip
write_sdf -view setup_view -recompute_parallel_arcs outputs/cordic_chip_ss.sdf
write_sdf -view hold_view  -recompute_parallel_arcs outputs/cordic_chip_ff.sdf
saveNetlist outputs/cordic_chip_gls.v
puts "\n================= SDF EXPORT DONE ================="
exit
