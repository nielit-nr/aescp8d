#!/bin/bash
# Step 8: gate-level simulation of aes128_top with SCL cp8d cell models (specify delays, max corner).
# Usage:  ./run_gl_sim.sh            -> synthesized netlist (syn/aes128_syn.v)
#         ./run_gl_sim.sh route      -> post-route netlist  (pnr/3_route.v)
#         ./run_gl_sim.sh chip [route] -> whole chip: syn/chip_top.v (SPAD00 pad models) + core netlist
#         add "vcd" as 2nd arg to dump tb_top.vcd for GTKWave
set -e
HERE=$(cd "$(dirname "$0")" && pwd); PRJ=$(dirname "$HERE")
CELLS=/home/vlsi/my_dtech/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks/scl_cp8d/libs.ref/digital_cp8d/verilog/cp8d.v
DEFS=""
if [ "$1" = chip ]; then DEFS="-DCHIP"; shift; CHIP=$PRJ/syn/chip_top.v; fi
case "${1:-syn}" in
  syn)   NET=$PRJ/syn/aes128_syn.v ;;
  route) NET=$PRJ/pnr/3_route.v ;;
  rtl)   NET=$PRJ/rtl/aes128_top.v; CELLS="" ;;
  *)     NET=$1 ;;
esac
[ -f "$NET" ] || { echo "ERROR: $NET not found"; exit 1; }
echo "Netlist: $NET"
cd "$HERE"
iverilog -gspecify -Tmax $DEFS -o tb_top.vvp $CELLS "$NET" $CHIP tb_top.v
vvp -n tb_top.vvp $([ "$2" = vcd ] && echo +vcd)
