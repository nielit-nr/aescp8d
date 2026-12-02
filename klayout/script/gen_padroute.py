#!/usr/bin/env python3
"""gen_padroute.py -- pad-to-core connections for the final chip, from the routed core DEF.

Writes a GDS with one cell (AES_PADROUTE, chip coordinates, instanced at (0,0) under the top cell):
  * signal bridges: metal2 from each core pin to its pad tab (SPAD00 OUT1 / ASPAD00 PADIN)
  * VDD / VSS straps from PVDD01 / PVSS01 to the core rings, each <= 20 um wide (max metal width 25 um):
      - net of the OUTER ring: metal2 straight from the pad onto the ring
      - net of the INNER ring: metal2 from the pad into the edge band, via array, metal1 across the
        outer ring (metal2 there), via array up onto the inner ring
Design rules used (SCL cp8d): M1 w1.7/s1.2, M2 w2.0/s1.4, via 1.5x1.5 / s1.5, M1 & M2 enclosure of via 0.5.

usage: python3 gen_padroute.py <routed.def> <out.gds>
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from padmap import pads, ASSIGN, CORE_ORIGIN
from gdslib import write_rects

M1, VIA, M2 = (8, 0), (9, 0), (10, 0)
STRAP_W, STRAP_GAP = 20.0, 3.0
INTO_PAD = 8.0                  # overlap into the pad's own metal2
BAND_M2, BAND_M1 = 20.0, 12.0   # inner-net strap: metal2 reaches 20 um in, metal1 starts 12 um in
CUT, CUT_SP, ENC = 1.5, 1.5, 0.5

def_path, out_gds = sys.argv[1], sys.argv[2]
txt = open(def_path).read()
dbu = float(re.search(r'UNITS DISTANCE MICRONS (\d+)', txt).group(1))
die = [float(v) / dbu for v in re.search(r'DIEAREA \( (-?\d+) (-?\d+) \) \( (-?\d+) (-?\d+) \)', txt).groups()]
OX, OY = CORE_ORIGIN

# ---------- pins ----------
def orient(x, y, o):
    return {'N': (x, y), 'S': (-x, -y), 'W': (-y, x), 'E': (y, -x),
            'FN': (-x, y), 'FS': (x, -y), 'FW': (y, x), 'FE': (-y, -x)}[o]
pins = {}
pin_sec = re.search(r'\nPINS \d+ ;(.*?)\nEND PINS', txt, re.S).group(1)
for blk in re.split(r'\n\s*- ', pin_sec)[1:]:
    name = blk.split()[0].replace('\\', '')
    m = re.search(r'LAYER (\w+) \( (-?\d+) (-?\d+) \) \( (-?\d+) (-?\d+) \)', blk)
    p = re.search(r'(?:PLACED|FIXED) \( (-?\d+) (-?\d+) \) (\w+)', blk)
    if not (m and p): continue
    pts = [orient(int(m.group(i)), int(m.group(i + 1)), p.group(3)) for i in (2, 4)]
    x = sorted(q[0] for q in pts); y = sorted(q[1] for q in pts)
    px, py = int(p.group(1)), int(p.group(2))
    pins[name] = (m.group(1), (x[0] + px) / dbu + OX, (y[0] + py) / dbu + OY, (x[1] + px) / dbu + OX, (y[1] + py) / dbu + OY)

# ---------- rings (vertical metal2 segments on the left / right) ----------
rings = {}
sn = re.search(r'\nSPECIALNETS \d+ ;(.*?)\nEND SPECIALNETS', txt, re.S).group(1)
for blk in re.split(r'\n\s*- ', sn)[1:]:
    net = blk.split()[0]
    for m in re.finditer(r'(metal2) (\d+) \+ SHAPE RING \( (\d+) (\d+) \) \( (\d+) (\d+) \)', blk):
        w = int(m.group(2)) / dbu; x0, y0, x1, y1 = (int(m.group(i)) / dbu for i in range(3, 7))
        if x0 == x1:   # vertical
            rings.setdefault(net, []).append((x0 - w/2 + OX, min(y0, y1) + OY, x0 + w/2 + OX, max(y0, y1) + OY))
def ring(net, side):
    segs = rings[net]; return min(segs) if side == 'L' else max(segs)
outer = min(rings, key=lambda n: ring(n, 'L')[0])
print('rings:', {n: [round(v, 2) for v in ring(n, 'L')[:3:2]] for n in rings}, ' outer =', outer)

R = []
def rect(l, x0, y0, x1, y1): R.append(l + (min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)))
def vias(x0, y0, x1, y1):
    """via array inside a metal1/metal2 overlap box, keeping the 0.5 um enclosure."""
    x0, y0, x1, y1 = x0 + ENC, y0 + ENC, x1 - ENC, y1 - ENC
    nx = int((x1 - x0 + CUT_SP) // (CUT + CUT_SP)); ny = int((y1 - y0 + CUT_SP) // (CUT + CUT_SP))
    if nx < 1 or ny < 1: raise SystemExit('via box too small')
    sx = x0 + (x1 - x0 - (nx * CUT + (nx - 1) * CUT_SP)) / 2; sy = y0 + (y1 - y0 - (ny * CUT + (ny - 1) * CUT_SP)) / 2
    for i in range(nx):
        for j in range(ny):
            cx, cy = sx + i * (CUT + CUT_SP), sy + j * (CUT + CUT_SP); rect(VIA, cx, cy, cx + CUT, cy + CUT)
    return nx * ny

warn = 0
# ---------- signal bridges ----------
for d in pads():
    if 'num' not in d: continue
    port = ASSIGN[d['num']]; s = d['side']; t0, t1 = d['span']; E = d['edge']
    if port not in pins: print('ERROR: pin %s not in DEF' % port); warn += 1; continue
    lay, x0, y0, x1, y1 = pins[port]
    if lay != 'metal2': print('WARNING: pin %s on %s (expected metal2)' % (port, lay)); warn += 1
    inw = {'B': 1, 'L': 1, 'T': -1, 'R': -1}[s]                 # inward direction sign
    if s in 'BT': p0, p1, q0, q1 = x0, x1, y0, y1
    else:         p0, p1, q0, q1 = y0, y1, x0, x1
    depth = max(abs(q0 - E), abs(q1 - E))                     # how far the pin reaches in from the edge
    off = max(t0 - p0, p1 - t1, 0)
    off = 0.0 if off < 1e-6 else off
    if off > 6.0: print('WARNING: pin %s is %.2f um off its pad tab' % (port, off)); warn += 1
    a, b = min(t0, p0), max(t1, p1)
    core_part = (a, E, b, E + inw * depth)                     # along-edge x in-depth, core side
    pad_part = (t0, E - inw * 2.5, t1, E)                      # 2.5 um onto the tab (inside the tab metal)
    for (u0, v0, u1, v1) in (core_part, pad_part):
        rect(M2, *((u0, v0, u1, v1) if s in 'BT' else (v0, u0, v1, u1)))
    print('  %-8s PAD%-2d %s pin %.2f..%.2f  tab %.2f..%.2f  %s' % (port, d['num'], s, p0, p1, t0, t1, 'ok' if off == 0 else 'bridged %.2f' % off))

# ---------- power straps ----------
for d in pads():
    if not d['master'].startswith('PV'): continue
    net = 'VDD' if d['master'] == 'PVDD01' else 'VSS'
    s = d['side']; a, b = d['span']; E = d['edge']; inw = 1 if s == 'L' else -1
    n = max(1, int((b - a + STRAP_GAP) // (STRAP_W + STRAP_GAP)))
    gap = (b - a - n * STRAP_W) / max(n - 1, 1) if n > 1 else 0
    rg = ring(net, s); far = rg[2] if s == 'L' else rg[0]     # far edge of the target ring
    nv = 0
    for k in range(n):
        y0 = a + (b - a - n * STRAP_W - (n - 1) * gap) / 2 + k * (STRAP_W + gap); y1 = y0 + STRAP_W
        if net == outer:
            rect(M2, E - inw * INTO_PAD, y0, far, y1)
            nv = 0
        else:
            rect(M2, E - inw * INTO_PAD, y0, E + inw * BAND_M2, y1)
            rect(M1, E + inw * BAND_M1, y0, far, y1)
            bx0, bx1 = sorted((E + inw * BAND_M1, E + inw * BAND_M2))    # metal1 / metal2 overlap in the band
            nv += vias(bx0, y0, bx1, y1)
            nv += vias(min(rg[0], rg[2]), y0, max(rg[0], rg[2]), y1)
    print('  %-4s %s %s  %d strap(s) x %.0f um%s' % (net, d['master'], s, n, STRAP_W, '' if net == outer else ', %d vias' % nv))

write_rects(out_gds, 'AES_PADROUTE', R)
print('wrote %s  (%d shapes)%s' % (out_gds, len(R), '  -- %d WARNING(S), check above' % warn if warn else ''))
sys.exit(1 if warn else 0)
