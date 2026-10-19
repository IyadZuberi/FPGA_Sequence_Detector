# Builds the design from the sources in this repository and writes the bitstream.
#
#   vivado -mode batch -source scripts/build.tcl
#
# Run it from the repository root. The Vivado project is created in build/vivado.

set root  [file normalize [file join [file dirname [info script]] ..]]
set proj  [file join $root build vivado]

create_project -force sequence_detector $proj -part xc7a200tsbg484-1

add_files [glob [file join $root rtl *.vhd]]
add_files -fileset constrs_1 [file join $root constraints Nexys_Video.xdc]
set_property top Sequence_Detector [current_fileset]

launch_runs synth_1 -jobs 4
wait_on_run synth_1

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

# reports kept next to the project
open_run impl_1
report_utilization    -file [file join $proj utilization.rpt]
report_timing_summary -file [file join $proj timing.rpt]
report_power          -file [file join $proj power.rpt]

puts "Bitstream: [file join $proj sequence_detector.runs impl_1 Sequence_Detector.bit]"
