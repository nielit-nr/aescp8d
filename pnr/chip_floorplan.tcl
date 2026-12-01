# Chip-level floorplan: AES128 core + IO pad ring (3mm x 3mm)
# Run:  openroad pnr/chip_floorplan.tcl   (from /home/vlsi/OpenLane/designs/prj_1)
source pnr/common.tcl

read_verilog $PROJECT_DIR/syn/aes128_syn.v
read_verilog $PROJECT_DIR/syn/chip_top.v
link_design chip_top

# Die 3000x3000; core area inside the 304.9um pad ring (+ ~45um margin for routing)
initialize_floorplan -die_area "0 0 3000 3000" \
                     -core_area "350 350 2650 2650" -site CORE
make_tracks

# Site names from tech_cp8d.lef: IO, corner
make_io_sites -horizontal_site IO -vertical_site IO -corner_site corner -offset 0

# Corners
place_corners CORNER

# ---- WEST: power + control inputs ----
place_pad -master PVDD01 -row IO_WEST -location 340 vdd_w
place_pad -row IO_WEST -location 630 u_clk
place_pad -row IO_WEST -location 920 u_rst_n
place_pad -row IO_WEST -location 1210 u_start
place_pad -row IO_WEST -location 1500 u_mode
place_pad -row IO_WEST -location 1790 u_ld_data
place_pad -row IO_WEST -location 2080 u_ld_key
place_pad -master PVSS01 -row IO_WEST -location 2370 vss_w

# ---- NORTH: din[7:0] ----
place_pad -row IO_NORTH -location 340 u_din0
place_pad -row IO_NORTH -location 630 u_din1
place_pad -row IO_NORTH -location 920 u_din2
place_pad -row IO_NORTH -location 1210 u_din3
place_pad -row IO_NORTH -location 1500 u_din4
place_pad -row IO_NORTH -location 1790 u_din5
place_pad -row IO_NORTH -location 2080 u_din6
place_pad -row IO_NORTH -location 2370 u_din7

# ---- SOUTH: dout[7:0] ----
place_pad -row IO_SOUTH -location 340 u_dout0
place_pad -row IO_SOUTH -location 630 u_dout1
place_pad -row IO_SOUTH -location 920 u_dout2
place_pad -row IO_SOUTH -location 1210 u_dout3
place_pad -row IO_SOUTH -location 1500 u_dout4
place_pad -row IO_SOUTH -location 1790 u_dout5
place_pad -row IO_SOUTH -location 2080 u_dout6
place_pad -row IO_SOUTH -location 2370 u_dout7

# ---- EAST: power + status outputs ----
place_pad -master PVSS01 -row IO_EAST -location  800 vss_e
place_pad -row IO_EAST -location 1300 u_busy
place_pad -row IO_EAST -location 1700 u_done
place_pad -master PVDD01 -row IO_EAST -location 2200 vdd_e

# Fill gaps in the ring (use filler cells if the PDK provides them)
# place_io_fill -row IO_NORTH -row IO_SOUTH -row IO_WEST -row IO_EAST <FILLER_MASTERS>

remove_io_rows
write_def $PROJECT_DIR/pnr/1_chip_floorplan.def
