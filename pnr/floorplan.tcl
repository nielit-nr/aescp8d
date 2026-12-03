source common.tcl
read_verilog /home/vlsi/OpenLane/designs/prj_1/syn/aes128_syn.v

link_design aes128_top

# Timing constraints
read_sdc /home/vlsi/OpenLane/designs/prj_1/aes128.sdc

# Die = the frame3mmx3mm core opening (304.9 .. 2695.1 -> 2390.2 um), so the core edge touches the pad tabs.
# Core area 60 um in: the power rings sit ~32-57 um from the edge, leaving a free band for the
# pad-to-ring power straps (pads carry a metal1 VDD bus right at the edge).
initialize_floorplan -die_area {0 0 2390.2 2390.2} -core_area {60 60 2330.2 2330.2} -sites CORE

# Keep only every second row (as in SCL's floorplan_cp8d.tcl). With 2 metals, cp8d cells use most of
# metal1 inside and carry metal2 pin pads, so wires cannot cross cells; the empty rows become
# 25.35 um routing channels. Must run before pdngen (rails follow the rows) and before placement.
set _i 0
foreach _row [[ord::get_db_block] getRows] {
    if {$_i % 2 != 0} { odb::dbRow_destroy $_row }
    incr _i
}
puts "Kept [llength [[ord::get_db_block] getRows]] of $_i rows (alternate rows removed for routing channels)"

# Tracks on the 3.9 um cell grid (site 3.9, row 25.35 = 6.5 x 3.9).
# LEF default metal1 pitch 3.7 misaligns pins -> DRT-0085 pin-access errors.
make_tracks metal1 -x_offset 1.95 -x_pitch 3.9 -y_offset 1.95 -y_pitch 3.9
make_tracks metal2 -x_offset 1.95 -x_pitch 3.9 -y_offset 1.95 -y_pitch 3.9

# ---------------- Power grid (before placement) ----------------
add_global_connection -net VDD -pin_pattern {^VDD$}    -power
add_global_connection -net VSS -pin_pattern {^GROUND$} -ground
global_connect

set_voltage_domain -power VDD -ground VSS

define_pdn_grid -name core_grid -voltage_domains CORE
# Core ring (VDD outer, VSS inner); pad straps come from klayout/script/gen_padroute.py
add_pdn_ring   -grid core_grid -layers {metal1 metal2} -widths {10 10} -spacings {5 5} -core_offsets {5 5}
# Standard-cell rails on metal1
add_pdn_stripe -grid core_grid -layer metal1 -followpins
# Vertical straps on metal2
add_pdn_stripe -grid core_grid -layer metal2 -width 6 -pitch 150 -offset 75
add_pdn_connect -grid core_grid -layers {metal1 metal2}

pdngen
# ----------------------------------------------------------------

# Pins: each one on metal2 at the die edge, opposite its pad tab in frame3mmx3mm,
# plus routing blockages along the edge.  Regenerate with: python3 ../klayout/script/gen_pins.py
source pin_placement.tcl

# cells now use ~54 % of the remaining rows -> target density must be above that
global_placement -density 0.62 -routability_driven
detailed_placement
check_placement

write_def 1_floorplan.def
write_db  1_floorplan.odb
