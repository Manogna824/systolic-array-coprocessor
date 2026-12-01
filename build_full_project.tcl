# ============================================================================
# Vivado Automated Build Script for Zybo Z7-10 (xc7z010clg400-1)
# Integrates Onboard Micro-USB UART (MIO 48..49) directly with Systolic Array
# ============================================================================

set proj_dir "c:/Users/manog/OneDrive/Pictures/Documents/ai_hardware/project_1"
set proj_name "project_1"
set target_part "xc7z010clg400-1"
set src_dir "c:/Users/manog/OneDrive/Pictures/Documents/ai_hardware"

puts "==> Creating / Opening Vivado Project for Zybo Z7-10..."
if {[file exists "$proj_dir/$proj_name.xpr"]} {
    open_project "$proj_dir/$proj_name.xpr"
} else {
    create_project $proj_name $proj_dir -part $target_part -force
}

# Add Verilog Source Files
set verilog_files [glob -nocomplain "$src_dir/*.v"]
if {[llength $verilog_files] > 0} {
    add_files -norecurse $verilog_files
}

# Add XDC Constraints
if {[file exists "$src_dir/zybo_z7_10.xdc"]} {
    add_files -fileset constrs_1 -norecurse "$src_dir/zybo_z7_10.xdc"
}

set_property top fpga_top [current_fileset]
update_compile_order -fileset sources_1

puts "==> Resetting and Running Synthesis..."
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1

puts "==> Running Implementation & Generating Bitstream..."
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

puts "==> BUILD COMPLETE! Bitstream ready at: $proj_dir/$proj_name.runs/impl_1/fpga_top.bit"
