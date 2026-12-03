# ---------------- Step 2: Clock Tree Synthesis ----------------
source common.tcl
read_db  1_floorplan.odb
read_sdc /home/vlsi/OpenLane/designs/prj_1/aes128.sdc

# Wire RC from the tech LEF (used for timing estimates)
# LEF CPERSQDIST (0.011 pF/um2) is unrealistic -> explicit values
# R: 0.04 ohm/sq / 2um = 2e-5 kohm/um ; C: ~0.1 fF/um = 1e-4 pF/um
set_wire_rc -signal -resistance 2e-5 -capacitance 1e-4
set_wire_rc -clock  -resistance 2e-5 -capacitance 1e-4

# repair_design disabled: it inserted ~1050 buffers (lib max_transition 1.5 ns on the 128-wide
# control nets), +65 % cells and nets, and 2-metal detailed routing could not converge.
# SCL's sample flow does not run it either. Timing at 10 MHz keeps a large margin; check slews with
# report_check_types -max_slew after routing.
estimate_parasitics -placement
# repair_design
# detailed_placement
report_checks -path_delay max -format full_clock_expanded > 2_pre_cts_timing.rpt

# BUFF00 as CTS buffer (CDRI0x clock drivers crash TritonCTS characterization)
clock_tree_synthesis -root_buf BUFF00 -buf_list {BUFF00} -sink_clustering_enable
set_propagated_clock [all_clocks]

# Legalize the newly inserted clock buffers
detailed_placement

# Post-CTS timing repair (setup first, then hold)
estimate_parasitics -placement
repair_timing -setup
repair_timing -hold -hold_margin 0.2
detailed_placement
check_placement

estimate_parasitics -placement
report_clock_skew                          > 2_cts_skew.rpt
report_checks -path_delay max -format full_clock_expanded > 2_cts_setup.rpt
report_checks -path_delay min -format full_clock_expanded > 2_cts_hold.rpt
report_tns
report_wns
report_clock_skew

write_def 2_cts.def
write_db  2_cts.odb
