#!/bin/bash
# Step 7: LVS for aes128_top (core) with the SCL cp8d KLayout runset.
#   1. routed netlist (with VDD/VSS pins) -> CDL schematic   (verilog2spice.py)
#   2. routed DEF + std-cell GDS          -> layout GDS      (def2gds.py)
#   3. KLayout LVS: extract layout netlist, compare to CDL
# Usage:  ./run_lvs.sh [routed.def] [routed_pwr.v]
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
PRJ=$(dirname "$HERE")
export PDK_ROOT=/home/vlsi/my_dtech/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks
export PDK=scl_cp8d
LIB=$PDK_ROOT/$PDK/libs.ref/digital_cp8d
TOP=aes128_top

DEF=${1:-$PRJ/pnr/3_route.def}
VNET=${2:-$PRJ/pnr/3_route_pwr.v}
OUT=$HERE/lvs_drc
mkdir -p "$OUT"
for f in "$DEF" "$VNET"; do [ -f "$f" ] || { echo "ERROR: $f not found (run pnr/route.tcl first)"; exit 1; }; done

echo "== 1. Verilog -> CDL"
cp "$LIB/cdl/core_iolib_cp8d.cdl" "$OUT/"
python3 "$HERE/script/fix_cdl.py" "$OUT/core_iolib_cp8d.cdl"
( cd "$OUT" && python3 "$HERE/script/verilog2spice.py" \
    -spice core_iolib_cp8d.cdl -verilog "$VNET" -output $TOP.cdl \
    -pos_pwr VDD -neg_pwr VSS -delimiter )

echo "== 2. DEF -> GDS"
klayout -b -zz -rd in_def="$DEF" -rd out_gds="$OUT/$TOP.gds" -r "$HERE/script/def2gds.py"

echo "== 3. LVS"
( cd "$OUT" && klayout -b -r $PDK_ROOT/$PDK/libs.tech/klayout/tech/lvs/lvs_os_scl_cp8d.lvs \
    -rd input=$TOP.gds -rd top_cell=$TOP \
    -rd schematic1=$TOP.cdl -rd target_netlist1=${TOP}_extracted.cir \
    -rd report=$TOP.lvsdb 2>&1 | tee lvs.log )

echo
grep -iE "netlists (don't )?match|mismatch|congratulations|ERROR" "$OUT/lvs.log" | tail -5
echo "Report: $OUT/$TOP.lvsdb   (open in KLayout: Tools > Netlist Browser)"
