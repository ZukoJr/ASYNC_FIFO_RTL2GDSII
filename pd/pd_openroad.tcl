# OpenROAD PD flow for async_fifo (sky130_fd_sc_hd)
# Run from project2/pd :  openroad -exit pd_openroad.tcl | tee pd.log
# Edit PDK_DIR below to where sky130A lives (OpenLane / open_pdks install).

set PDK_DIR  $::env(HOME)/.volare/sky130A     ;# <-- change to your sky130A path
set LIB_DIR  $PDK_DIR/libs.ref/sky130_fd_sc_hd
set LIB      $LIB_DIR/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
set TLEF     $LIB_DIR/techlef/sky130_fd_sc_hd__nom.tlef
set LEF      $LIB_DIR/lef/sky130_fd_sc_hd.lef
set NETLIST  ../synthesis/async_fifo_netlist.v
set SDC      ../sta/async_fifo.sdc

file mkdir results reports

# ---------- read ----------
read_liberty $LIB
read_lef $TLEF
read_lef $LEF
read_verilog $NETLIST
link_design async_fifo
read_sdc $SDC

set_dont_use {sky130_fd_sc_hd__probe_p_8 sky130_fd_sc_hd__probec_p_8 sky130_fd_sc_hd__lpflow_*}
set_wire_rc -signal -layer met2
set_wire_rc -clock  -layer met5

# ---------- floorplan ----------
initialize_floorplan -utilization 40 -aspect_ratio 1 -core_space 10 -site unithd
make_tracks

# ---------- power / tap ----------
add_global_connection -net VDD -pin_pattern {^VPWR$} -power
add_global_connection -net VDD -pin_pattern {^VPB$}  -power
add_global_connection -net VSS -pin_pattern {^VGND$} -ground
add_global_connection -net VSS -pin_pattern {^VNB$}  -ground
global_connect
set_voltage_domain -name CORE -power VDD -ground VSS

tapcell -distance 14 -tapcell_master sky130_fd_sc_hd__tapvpwrvgnd_1

define_pdn_grid -name grid -voltage_domains CORE
add_pdn_stripe -grid grid -layer met1 -width 0.48 -followpins
add_pdn_stripe -grid grid -layer met4 -width 1.6 -pitch 27.14 -offset 13.57
add_pdn_stripe -grid grid -layer met5 -width 1.6 -pitch 27.2  -offset 13.6
add_pdn_connect -grid grid -layers {met1 met4}
add_pdn_connect -grid grid -layers {met4 met5}
pdngen

# ---------- placement ----------
global_placement -skip_io -density 0.5
place_pins -hor_layers met3 -ver_layers met2
global_placement -routability_driven -density 0.5

# buffer high-fanout nets, fix slew/cap (this fixes the raddr problem)
estimate_parasitics -placement
repair_design
detailed_placement
check_placement -verbose
report_checks -path_delay max -group_count 3 > reports/post_place.rpt
report_wns; report_tns

# ---------- CTS ----------
clock_tree_synthesis -root_buf sky130_fd_sc_hd__clkbuf_16 \
    -buf_list {sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8} \
    -sink_clustering_enable
set_propagated_clock [all_clocks]
estimate_parasitics -placement
detailed_placement
repair_timing -setup -hold -verbose
detailed_placement
check_placement -verbose
report_checks -path_delay max -group_count 3 > reports/post_cts_setup.rpt
report_checks -path_delay min -group_count 3 > reports/post_cts_hold.rpt
report_wns; report_tns

# ---------- route ----------
set_routing_layers -signal met1-met5 -clock met1-met5
global_route -congestion_iterations 30 -verbose
estimate_parasitics -global_routing
repair_timing -setup -hold -verbose
detailed_route -verbose 1

# ---------- finish ----------
filler_placement {sky130_fd_sc_hd__fill_1 sky130_fd_sc_hd__fill_2 sky130_fd_sc_hd__fill_4 sky130_fd_sc_hd__fill_8}
estimate_parasitics -global_routing
report_checks -path_delay max -group_count 5 > reports/final_setup.rpt
report_checks -path_delay min -group_count 5 > reports/final_hold.rpt
report_wns; report_tns
report_design_area
report_power > reports/power.rpt

write_def     results/async_fifo.def
write_verilog results/async_fifo_pnr.v
write_sdc     results/async_fifo_pnr.sdc
write_db      results/async_fifo.odb
