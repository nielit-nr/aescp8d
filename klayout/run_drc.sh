#!/bin/bash
# SCL cp8d KLayout DRC on any GDS.   Usage: ./run_drc.sh <file.gds> [top_cell] [report_base]
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
DECK=/home/vlsi/my_dtech/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks/scl_cp8d/libs.tech/klayout/tech/drc/cp8d_drc.drc
GDS=$(realpath "$1"); TOP=${2:-}; BASE=${3:-${GDS%.gds}_drc}
[ -f "$GDS" ] || { echo "usage: $0 <file.gds> [top_cell] [report_base]"; exit 1; }
klayout -b -r "$DECK" -rd input="$GDS" ${TOP:+-rd top_cell=$TOP} -rd report1="$BASE.lyrdb" 2>&1 | tee "$BASE.log"
python3 "$HERE/script/lyrdb2txt.py" "$BASE.lyrdb" "$BASE.txt" "$(basename "$GDS")"
echo "Details: open $BASE.lyrdb in KLayout (Tools > Marker Browser)"
