#!/usr/bin/env python3
"""Make SCL core_iolib_cp8d.cdl readable and LVS-comparable for KLayout (working copy only).

The pad resistors are written as parameterised sub-circuits that KLayout cannot read:
    .SUBCKT RNW N1 N2  W='W' L='L'
    R1 N1 N2 '1000*(L/W)' RNW
    .ENDS
    XR1 PADIN 3 RNW W=45u L=14.5u          (inside SPAD00, OTPD0x, ...)
SCL's KLayout LVS deck extracts these as resistor DEVICES of class RNW / RPP / RPN / RDIFFN / RDIFFP
(R only). So each call becomes a device with the same model and value:
    R1 PADIN 3 322.222 RNW                  (R = sheet x L/W, sheet from the sub-circuit)
and the parameterised sub-circuits are removed. Standard cells are untouched.
"""
import re, sys
p = sys.argv[1]; s = open(p).read()
# sheet value per resistor model, from  .SUBCKT <m> N1 N2 W='W' L='L' / R1 N1 N2 '<k>*(L/W)' <m> / .ENDS
sheet = {}
def drop(m):
    sheet[m.group(2).upper()] = float(m.group(3)); return ''
s, nsub = re.subn(r"(?im)^(\.SUBCKT\s+(\w+)\s+N1\s+N2\s+W='W'\s+L='L'[ \t]*\n\s*R\w*\s+N1\s+N2\s+'([\d.]+)\*\(L/W\)'[^\n]*\n\.ENDS[^\n]*\n?)", drop, s)
units = {'u': 1e-6, 'n': 1e-9, 'm': 1e-3, '': 1.0}
def call(m):
    inst, a, b, model, w, wu, l, lu = m.groups()
    k = sheet[model.upper()]
    r = k * (float(l) * units[lu.lower()]) / (float(w) * units[wu.lower()])
    return 'R%s %s %s %.6g %s' % (inst[1:], a, b, r, model)
pat = r"(?im)^(X\S+)\s+(\S+)\s+(\S+)\s+(%s)\s+W=([\d.]+)([unm]?)\s+L=([\d.]+)([unm]?)[ \t]*$" % '|'.join(sheet) if sheet else None
ncall = 0
if pat:
    s, ncall = re.subn(pat, call, s)
open(p, 'w').write(s)
print('fix_cdl: %d resistor models (%s) -> %d calls turned into devices, in %s'
      % (nsub, ', '.join('%s %g/sq' % kv for kv in sheet.items()), ncall, p))
