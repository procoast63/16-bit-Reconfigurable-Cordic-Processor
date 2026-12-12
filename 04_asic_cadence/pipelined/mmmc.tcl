# ============================================================================
# mmmc.tcl -- Multi-Mode Multi-Corner setup for Innovus (SCL 180nm fs120 6M1L)
# WHAT: setup checked at SS (slow) corner, hold checked at FF (fast) corner.
# WHY : a chip must meet setup when slow and hold when fast. No Cadence cap
#       table ships with this kit (only Synopsys TLU+), so RC is estimated
#       from LEF layer R/C -- fine for a learning layout, noted as a limitation.
# ============================================================================
set SCL /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
create_library_set -name ss_lib -timing [list $SCL/liberty/lib_flow_ss/tsl18fs120_scl_ss.lib]
create_library_set -name ff_lib -timing [list $SCL/liberty/lib_flow_ff/tsl18fs120_scl_ff.lib]
create_rc_corner   -name rc_typ
create_delay_corner -name ss_dc -library_set ss_lib -rc_corner rc_typ
create_delay_corner -name ff_dc -library_set ff_lib -rc_corner rc_typ
create_constraint_mode -name func -sdc_files [list outputs/cordic_processor_pipelined.sdc]
create_analysis_view -name setup_view -constraint_mode func -delay_corner ss_dc
create_analysis_view -name hold_view  -constraint_mode func -delay_corner ff_dc
set_analysis_view -setup [list setup_view] -hold [list hold_view]
