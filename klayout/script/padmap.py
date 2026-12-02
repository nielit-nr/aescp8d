"""Pad assignment for aes128_top in SCL frame3mmx3mm, and the pad pin geometry read from the frame GDS.

Frame: 3000 x 3000 um, pad ring depth 304.9 um -> core opening (304.9 .. 2695.1).
Core (aes128_top) die is 2390.2 x 2390.2 placed at CORE_ORIGIN, so its edges coincide with the opening.
Frame numbering (labels in the GDS): PAD1-7 bottom (left->right), PAD8-12 right (bottom->top),
PAD13-19 top (right->left), PAD20-24 left (top->bottom). Odd = ASPAD00, even = SPAD00.
  SPAD00 : input pad, bond pad -> series R -> OUT1   (core input connects to OUT1, label PADn_OUT)
  ASPAD00: ESD-diode pad, core net connects directly to the bond pad (PADIN, label PADn)
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gdslib import read, tf

FRAME_GDS = '/home/vlsi/PadFrame_cp8d/Padframe_database/pad_frame_gds/frame3mmx3mm.gds'
FRAME_CELL = 'frame3mmx3mm'
CORE_ORIGIN = (304.9, 304.9)
CORE_SIZE = 2390.2
EDGE_LO, EDGE_HI = 304.9, 2695.1          # core-opening edges in chip coordinates

# pad number -> core port.  12 inputs on SPAD00, 2 inputs + 10 outputs on ASPAD00.
ASSIGN = {
    # bottom
    1: 'dout[0]', 2: 'din[0]', 3: 'dout[1]', 4: 'din[1]', 5: 'dout[2]', 6: 'din[2]', 7: 'dout[3]',
    # right
    8: 'din[3]', 9: 'busy', 10: 'start', 11: 'done', 12: 'din[4]',
    # top
    13: 'dout[4]', 14: 'din[5]', 15: 'dout[5]', 16: 'din[6]', 17: 'dout[6]', 18: 'din[7]', 19: 'dout[7]',
    # left
    20: 'ld_key', 21: 'mode', 22: 'clk', 23: 'rst_n', 24: 'ld_data',
}

# core-facing metal2 contact of each pad master, local coords (x0, x1) at the inner edge (local y = 0)
TAB = {'SPAD00': (168.4, 170.9),      # OUT1
       'ASPAD00': (51.55, 86.55),     # PADIN tab
       'PVDD01': (20.0, 105.0),       # VDD metal2 (polygon chamfered at the corners -> use the straight part)
       'PVSS01': (34.0, 88.0)}        # GROUND metal2 (30.25 .. 91.55, keep 3.75 um margin)

def _side(ox, oy):
    if abs(ox - EDGE_LO) < 1e-3: return 'L'
    if abs(ox - EDGE_HI) < 1e-3: return 'R'
    if abs(oy - EDGE_LO) < 1e-3: return 'B'
    return 'T'

def pads():
    """List of dicts: master, side, num (signal pads), span (along-edge range, chip um), edge (chip coord of edge)."""
    cells = read(FRAME_GDS)
    refs = [r for r in cells[FRAME_CELL]['refs'] if r['name'] in TAB]
    texts = {t['s']: t['xy'][0] for t in cells[FRAME_CELL]['texts'] if t['s'].startswith('PAD') and not t['s'].endswith('_OUT')}
    out = []
    for r in refs:
        ox, oy = r['xy'][0]
        side = _side(ox, oy)
        a, b = TAB[r['name']]
        p0, p1 = tf((a, 0), r), tf((b, 0), r)
        if side in 'LR':
            span = (min(p0[1], p1[1]), max(p0[1], p1[1])); edge = p0[0]
        else:
            span = (min(p0[0], p1[0]), max(p0[0], p1[0])); edge = p0[1]
        d = {'master': r['name'], 'side': side, 'span': span, 'edge': edge, 'origin': (ox, oy)}
        if r['name'] in ('SPAD00', 'ASPAD00'):      # pad number = nearest PADn label of a pad of this cell
            far = tf((99.5, 180.0), r)               # bond-pad centre region
            d['num'] = int(min(texts, key=lambda k: (texts[k][0]-far[0])**2 + (texts[k][1]-far[1])**2)[3:])
        out.append(d)
    return out

def to_core(x, y):
    return x - CORE_ORIGIN[0], y - CORE_ORIGIN[1]

if __name__ == '__main__':
    for d in sorted(pads(), key=lambda d: (d['side'], d['span'][0])):
        print('%-8s %s  PAD%-3s %-8s span %.2f..%.2f  edge %.2f' % (d['master'], d['side'], d.get('num', ''),
              ASSIGN.get(d.get('num'), d['master'] if d['master'].startswith('PV') else '?'), d['span'][0], d['span'][1], d['edge']))
