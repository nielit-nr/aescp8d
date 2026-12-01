# 10 MHz clock (100 ns): S-box path is ~68 gate levels (~90 ns) in 0.8 um
create_clock -name clk -period 100.0 [get_ports clk]
set_clock_uncertainty 0.5 [get_clocks clk]
set_clock_transition 0.5 [get_clocks clk]

set inputs [delete_from_list [all_inputs] [get_ports clk]]
set_input_delay  10.0 -clock clk $inputs
set_output_delay 10.0 -clock clk [all_outputs]

set_driving_cell -lib_cell BUFF00 -pin OUT1 $inputs
set_load 0.05 [all_outputs]
