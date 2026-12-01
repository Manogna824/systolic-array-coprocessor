# ============================================================================
# Vivado Tcl Script: Synthesis, Implementation, Timing & Power Analysis
# Target Board: Zybo Z7-10 (Device: xc7z010clg400-1)
# ============================================================================

# 1. Run Synthesis
puts "--- STARTING VIVADO SYNTHESIS ---"
launch_runs synth_1 -jobs 4
wait_on_run synth_1

# 2. Run Implementation (Place & Route)
puts "--- STARTING VIVADO IMPLEMENTATION (PLACE & ROUTE) ---"
launch_runs impl_1 -jobs 4
wait_on_run impl_1

# 3. Open Implemented Design for Analysis
open_run impl_1

# 4. Generate Reports
puts "--- GENERATING TIMING, UTILIZATION, AND POWER REPORTS ---"
report_timing_summary -file timing_summary_report.txt
report_utilization -file utilization_report.txt
report_power -file power_report.txt

puts "===================================================================="
puts " SUCCESS: REPORTS GENERATED!"
puts " 1. Timing Report:      timing_summary_report.txt"
puts " 2. Resource Report:    utilization_report.txt"
puts " 3. Power Report:       power_report.txt"
puts "===================================================================="
