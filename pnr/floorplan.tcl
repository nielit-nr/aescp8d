source common.tcl
read_verilog /home/vlsi/OpenLane/designs/prj_1/syn/aes128_syn.v

link_design aes128_top

# Timing constraints
read_sdc /home/vlsi/OpenLane/designs/prj_1/aes128.sdc

# Die must fit the 3mm pad frame core opening (2390 x 2390 um)
initialize_floorplan -die_area {0 0 2390 2390} -core_area {30 30 2360 2360} -sites CORE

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
# Core ring (connect this ring to PVDD01 / PVSS01 in KLayout)
add_pdn_ring   -grid core_grid -layers {metal1 metal2} -widths {10 10} -spacings {5 5} -core_offsets {5 5}
# Standard-cell rails on metal1
add_pdn_stripe -grid core_grid -layer metal1 -followpins
# Vertical straps on metal2
add_pdn_stripe -grid core_grid -layer metal2 -width 6 -pitch 150 -offset 75
add_pdn_connect -grid core_grid -layers {metal1 metal2}

pdngen
# ----------------------------------------------------------------

# Pin placement: first rough placement, then constrain pins per side
# (check sides against pad positions in frame3mmx3mm.gds)
global_placement -skip_io
set_io_pin_constraint -pin_names {ld_data ld_key clk rst_n dout[0]} -region left:*
set_io_pin_constraint -pin_names {din[1] din[2] din[3] din[4] din[5] din[6] din[7]} -region top:*
set_io_pin_constraint -pin_names {dout[1] dout[2] dout[3] dout[4] dout[5] dout[6] dout[7]} -region bottom:*
set_io_pin_constraint -pin_names {din[0] done busy start mode} -region right:*

# metal1 is HORIZONTAL, metal2 is VERTICAL in tech_cp8d.lef
place_pins -hor_layers metal1 -ver_layers metal2

global_placement -density 0.26 -routability_driven
detailed_placement
check_placement

write_def 1_floorplan.def
write_db  1_floorplan.odb
