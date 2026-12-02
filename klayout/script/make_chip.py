# make_chip.py -- assemble the final chip GDS (KLayout batch script, KLayout >= 0.26)
#
#   top cell  = silicon number (from the SCL-provided OSxxxx.gds, kept as is)
#     + pad frame  instance at (0,0)                 (frame3mmx3mm.gds, unmodified)
#     + core       instance at (core_x, core_y)      (aes128_top.gds from def2gds.py)
#     + pad route  instance at (0,0)                 (pad_route.gds from gen_padroute.py, optional)
#
# klayout -b -rd sn_gds=../OS0297.gds -rd frame_gds=.../frame3mmx3mm.gds \
#            -rd core_gds=lvs_drc/aes128_top.gds [-rd route_gds=lvs_drc/pad_route.gds] -rd out_gds=chip.gds -r script/make_chip.py
# optional: -rd core_x=304.9 -rd core_y=304.9  -rd label_dx=0 -rd label_dy=0
import sys
import pya

def var(n, d=None):
    v = globals().get(n, d)
    if v is None:
        sys.stderr.write("ERROR: missing -rd %s=...\n" % n); sys.exit(1)
    return v

sn_gds, frame_gds, core_gds, out_gds = var("sn_gds"), var("frame_gds"), var("core_gds"), var("out_gds")
core_x, core_y = float(var("core_x", "304.9")), float(var("core_y", "304.9"))
label_dx, label_dy = float(var("label_dx", "0")), float(var("label_dy", "0"))
route_gds = var("route_gds", "")

def tops(f):
    l = pya.Layout(); l.read(f)
    return [c.name for c in l.top_cells() if not c.name.startswith("$$$")]

sn_top, frame_top, core_top = tops(sn_gds)[0], tops(frame_gds)[0], tops(core_gds)[0]
print("silicon-number top: %s   frame top: %s   core top: %s" % (sn_top, frame_top, core_top))

ly = pya.Layout()
ly.dbu = 0.001
route_top = tops(route_gds)[0] if route_gds else None
for f in (sn_gds, frame_gds, core_gds) + ((route_gds,) if route_gds else ()):
    ly.read(f)                       # same-name cells would merge: these files share none
for c in list(ly.each_cell()):       # drop KLayout PCell context helper cell, not real layout
    if c.name.startswith("$$$CONTEXT_INFO"):
        ly.delete_cell(c.cell_index())

top = ly.cell(sn_top)
um = lambda v: int(round(v / ly.dbu))
if label_dx or label_dy:             # optionally move the silicon-number label
    top.transform(pya.Trans(um(label_dx), um(label_dy)))
top.insert(pya.CellInstArray(ly.cell(frame_top).cell_index(), pya.Trans(0, 0)))
top.insert(pya.CellInstArray(ly.cell(core_top).cell_index(), pya.Trans(um(core_x), um(core_y))))
if route_top:                        # pad-to-core wires, drawn in chip coordinates
    top.insert(pya.CellInstArray(ly.cell(route_top).cell_index(), pya.Trans(0, 0)))
else:
    sys.stderr.write("WARNING: no route_gds given - pads are NOT connected to the core\n")

names = [c.name for c in ly.top_cells()]
bb = top.bbox()
print("top cells: %s" % names)
print("chip bbox: (%.3f, %.3f) - (%.3f, %.3f) um" % (bb.left*ly.dbu, bb.bottom*ly.dbu, bb.right*ly.dbu, bb.top*ly.dbu))
if names != [sn_top]:
    sys.stderr.write("WARNING: expected a single top cell '%s'\n" % sn_top)
if bb.left != 0 or bb.bottom != 0:
    sys.stderr.write("WARNING: bottom-left corner is not at (0,0)\n")
ly.write(out_gds)
print("wrote %s" % out_gds)
