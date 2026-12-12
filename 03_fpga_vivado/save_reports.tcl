# save_reports.tcl — writes the implemented design's reports to text files so they can be read later.
# RUN : after Implementation finishes and the Implemented Design is OPEN:  source save_reports.tcl
set here [file normalize [file dirname [info script]]]
set out  [file join $here reports [get_property NAME [current_project]]]
file mkdir $out
report_utilization                          -file [file join $out utilization.txt]
report_timing_summary -max_paths 10         -file [file join $out timing_summary.txt]
report_timing -from [all_registers] -to [all_registers] -max_paths 5 -file [file join $out critical_paths.txt]
report_power                                -file [file join $out power.txt]
report_methodology                          -file [file join $out methodology.txt]
puts "Reports written to $out"
