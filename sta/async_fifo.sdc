# Pre-layout SDC for async_fifo  (wclk 100 MHz, rclk 75 MHz)
# Units follow the sky130 lib: ns / pF

create_clock -name wclk -period 10.000 -waveform {0 5.000}   [get_ports wclk]
create_clock -name rclk -period 13.333 -waveform {0 6.667}   [get_ports rclk]

# Pre-CTS: ideal clocks, so model skew/jitter as uncertainty
set_clock_uncertainty -setup 0.25 [all_clocks]
set_clock_uncertainty -hold  0.10 [all_clocks]
set_clock_transition 0.15 [all_clocks]

# The two domains are unrelated. Pointer crossings go through 2-FF gray
# synchronizers, so they must not be timed as synchronous paths.
set_clock_groups -asynchronous -group [get_clocks wclk] -group [get_clocks rclk]

# Resets are async inputs; their release is handled by the on-chip 2-FF reset sync
set_false_path -from [get_ports {wrst_n rrst_n}]

# I/O constraints (40% of period budget for the outside world)
set_input_delay  -clock wclk -max 4.0 [get_ports {w_en wdata[*]}]
set_input_delay  -clock wclk -min 0.5 [get_ports {w_en wdata[*]}]
set_input_delay  -clock rclk -max 5.3 [get_ports r_en]
set_input_delay  -clock rclk -min 0.5 [get_ports r_en]

set_output_delay -clock wclk -max 4.0 [get_ports wfull]
set_output_delay -clock wclk -min 0.0 [get_ports wfull]
set_output_delay -clock rclk -max 5.3 [get_ports {rdata[*] rempty}]
set_output_delay -clock rclk -min 0.0 [get_ports {rdata[*] rempty}]

set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 -pin X [all_inputs]
set_load 0.05 [all_outputs]
