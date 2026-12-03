# ---------------- Step 3: Routing + Fill ----------------
set_thread_count [exec nproc]   ;# one thread per CPU core
source common.tcl
read_db  2_cts.odb
read_sdc /home/vlsi/OpenLane/designs/prj_1/aes128.sdc
set_propagated_clock [all_clocks]
# LEF CPERSQDIST (0.011 pF/um2) is unrealistic -> explicit values
# R: 0.04 ohm/sq / 2um = 2e-5 kohm/um ; C: ~0.1 fF/um = 1e-4 pF/um
set_wire_rc -signal -resistance 2e-5 -capacitance 1e-4
set_wire_rc -clock  -resistance 2e-5 -capacitance 1e-4

# Only 2 metal layers available
set_routing_layers -signal metal1-metal2 -clock metal1-metal2
set_global_routing_layer_adjustment metal1 0.0
set_global_routing_layer_adjustment metal2 0.1

global_route -guide_file 3_route.guide -congestion_iterations 100 -verbose

# Fill empty sites (well/implant continuity)
filler_placement {FILLER1 FILLER2 FILLER3 FILLER4 FILLER5 FILLER6}
check_placement

detailed_route -output_drc 3_route_drc.rpt -droute_end_iter 64 -verbose 1

# Post-route parasitics: estimate_parasitics -global_routing uses per-layer RC, which otherwise
# comes from the tech LEF (CPERSQDIST ~100x too high -> pF loads, microsecond slews, fake WNS).
set_layer_rc -layer metal1 -resistance 2e-5 -capacitance 1e-4
set_layer_rc -layer metal2 -resistance 2e-5 -capacitance 1e-4
estimate_parasitics -global_routing
report_checks -path_delay max > 3_route_setup.rpt
report_checks -path_delay min > 3_route_hold.rpt
report_check_types -max_slew -max_capacitance -violators > 3_route_slew.rpt   ;# repair_design is off: review slews
report_tns
report_wns

write_def 3_route.def
write_db  3_route.odb
write_verilog 3_route.v
write_verilog -include_pwr_gnd 3_route_pwr.v   ;# for LVS (CDL generation)
