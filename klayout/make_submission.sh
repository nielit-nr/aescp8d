#!/bin/bash
# Final chip GDS for tapeout: silicon-number top cell + pad frame + routed core,
# named per the submission guidelines, with DRC report (.txt) and md5 checksum.
#   Usage: ./make_submission.sh [version]        e.g. ./make_submission.sh v1
set -e
HERE=$(cd "$(dirname "$0")" && pwd); PRJ=$(dirname "$HERE")
SN=OS0297                      # silicon number = top cell name (case sensitive)
DESIGN=AES128                  # design name used in the file names
VER=${1:-v1}
DATE=$(date +%d%m%Y)           # ddmmyyyy
NAME=${SN}_${DESIGN}_${DATE}_${VER}
FRAME=/home/vlsi/PadFrame_cp8d/Padframe_database/pad_frame_gds/frame3mmx3mm.gds
CORE=$HERE/lvs_drc/aes128_top.gds          # produced by run_lvs.sh (def2gds)
DEF=$PRJ/pnr/3_route.def
ROUTE=$HERE/lvs_drc/pad_route.gds
OUT=$PRJ/submission; mkdir -p "$OUT"
[ -f "$CORE" ] || { echo "ERROR: $CORE missing - run ./run_lvs.sh first"; exit 1; }

echo "== 1a. pad-to-core wires and power straps (from $DEF)"
python3 "$HERE/script/gen_padroute.py" "$DEF" "$ROUTE" || { echo "ERROR: fix the warnings above first"; exit 1; }

echo "== 1b. assemble $NAME.gds"
klayout -b -rd sn_gds="$PRJ/$SN.gds" -rd frame_gds="$FRAME" -rd core_gds="$CORE" -rd route_gds="$ROUTE" \
        -rd out_gds="$OUT/$NAME.gds" -r "$HERE/script/make_chip.py"

echo "== 2. DRC"
"$HERE/run_drc.sh" "$OUT/$NAME.gds" "$SN" "$OUT/${NAME}_drc"

echo "== 3. md5"
( cd "$OUT" && md5sum "$NAME.gds" | tee "${NAME}_md5.txt" )
echo; ls -la "$OUT"
