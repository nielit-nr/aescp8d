#!/usr/bin/env python3
"""Turn a KLayout DRC report (.lyrdb XML) into a plain-text DRC report (for the _drc.txt submission)."""
import sys, collections, datetime
import xml.etree.ElementTree as ET
src, dst, gds = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "")
root = ET.parse(src).getroot()
desc = {}
def walk(cats, prefix=""):
    for c in cats.findall("category"):
        name = prefix + c.findtext("name", "")
        desc[name] = (c.findtext("description") or "").strip()
        sub = c.find("categories")
        if sub is not None: walk(sub, name + ".")
cats = root.find("categories")
if cats is not None: walk(cats)
cnt = collections.Counter()
items = root.find("items")
for it in (items.findall("item") if items is not None else []):
    cnt[(it.findtext("category") or "").strip("'")] += 1
total = sum(cnt.values())
with open(dst, "w") as f:
    f.write("DRC REPORT\n==========\n")
    f.write("Layout      : %s\nTop cell    : %s\nRule deck   : %s\nGenerated   : %s\n\n" % (
        gds, root.findtext("top-cell") or "", root.findtext("generator") or root.findtext("description") or "",
        datetime.datetime.now().strftime("%d-%m-%Y %H:%M")))
    f.write("%-40s %10s  %s\n" % ("Rule", "Violations", "Description"))
    f.write("-" * 90 + "\n")
    for name in sorted(desc):
        f.write("%-40s %10d  %s\n" % (name, cnt.get(name, 0), desc[name]))
    for name in sorted(set(cnt) - set(desc)):
        f.write("%-40s %10d\n" % (name, cnt[name]))
    f.write("-" * 90 + "\nTOTAL VIOLATIONS: %d\nRESULT: %s\n" % (total, "DRC CLEAN" if total == 0 else "NOT CLEAN"))
print("TOTAL VIOLATIONS: %d -> %s" % (total, dst))
