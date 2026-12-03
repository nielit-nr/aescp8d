#!/bin/bash
# (absolute paths: the SCL deck resolves relative netlist paths against the GDS folder)
# Chip-level LVS of the final GDS (top cell = silicon number) against frame3mmx3mm + aes128_top.
#   Usage: ./run_chip_lvs.sh <final.gds>          (needs lvs_drc/aes128_top.cdl from ./run_lvs.sh)
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SN=OS0297
GDS=$(realpath "${1:?usage: $0 <final.gds>}")
DECK=/home/vlsi/my_dtech/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks/scl_cp8d/libs.tech/klayout/tech/lvs/lvs_os_scl_cp8d.lvs
FRAME_CDL=/home/vlsi/PadFrame_cp8d/Padframe_database/pad_frame_cdl/frame3mmx3mm.cdl
OUT=$HERE/lvs_chip; mkdir -p "$OUT"
[ -f "$HERE/lvs_drc/aes128_top.cdl" ] || { echo "ERROR: run ./run_lvs.sh first"; exit 1; }
cp "$HERE/lvs_drc/core_iolib_cp8d.cdl" "$OUT/"
python3 "$HERE/script/gen_chip_cdl.py" "$HERE/lvs_drc/aes128_top.cdl" "$FRAME_CDL" $SN "$OUT/$SN.cdl"
( cd "$OUT" && klayout -b -r "$DECK" -rd input="$GDS" -rd top_cell=$SN \
    -rd schematic1="$OUT/$SN.cdl" -rd target_netlist1="$OUT/${SN}_extracted.cir" -rd report="$OUT/$SN.lvsdb" 2>&1 | tee lvs.log )
echo; grep -iE "netlists (don't )?match|mismatch|congratulations|ERROR" "$OUT/lvs.log" | tail -5
echo "Report: $OUT/$SN.lvsdb   (KLayout: Tools > Netlist Browser)"
