# Run from project2/sta :  sta -no_splash -exit sta_prelayout.tcl | tee sta_prelayout.rpt
read_liberty ../synthesis/sky130_fd_sc_hd__tt_025C_1v80.lib
read_verilog ../synthesis/async_fifo_netlist.v
link_design async_fifo
read_sdc async_fifo.sdc

puts "\n===== Sanity ====="
check_setup -verbose
report_clock_properties

puts "\n===== Setup (max) ====="
report_checks -path_delay max -group_count 5 -format full_clock_expanded -digits 3
puts "\n===== Hold (min) ====="
report_checks -path_delay min -group_count 5 -format full_clock_expanded -digits 3

puts "\n===== Summary ====="
report_wns
report_tns
puts "\n===== Violating setup paths, one per endpoint ====="
report_checks -path_delay max -slack_max 0 -unique_paths_to_endpoint -group_count 20 -format end
puts "\n===== Violating hold paths ====="
report_checks -path_delay min -slack_max 0 -group_count 20 -format end
report_checks -path_delay max -fields {fanout slew cap} -digits 3
