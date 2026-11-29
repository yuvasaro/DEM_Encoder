#!/usr/bin/env python3
"""Make a Quantus DSPF simulatable, and audit it for floating nodes.

Quantus extracts signal nets only. The standard cells' well pins (VNW_N,
VPW_P) are declared `physical_connection : device_layer` in the Liberty, which
means they are never routed -- the connection is made in silicon by the TAPSS
well strap. Innovus therefore leaves them unconnected, LVS is happy (Calibre
reads the wells straight out of the GDS), and Quantus writes each one as a
per-instance dangling node:

    XU71 U71:A1 U71:A2 U71:VNW_N U71:VPW_P VDD VSS U71:X HDBLVT20_AOI22_0P5
                        ^^^^^^^^^^^^^^^^^^^^^^^^^

Those nodes appear nowhere else in the file: no net record, no R, no C. Fed to
Spectre as-is, every NMOS bulk and every PMOS bulk in the design floats, and
the run either aborts with no DC path to ground or produces nonsense.

This rewrites them to VSS, which is what the silicon does. Everything else is
copied through untouched; the original file is never modified.

  ./patch_dspf.py in.dspf out.dspf
"""
import re
import sys
from collections import Counter

WELL_PINS = ("VNW_N", "VPW_P")
WELL_TIE = "VSS"


def join_continuations(lines):
    """Yield (text, n_source_lines) with DSPF '+' continuations folded in."""
    buf, count = None, 0
    for raw in lines:
        line = raw.rstrip("\n")
        if line.startswith("+"):
            buf = (buf or "") + " " + line[1:].strip()
            count += 1
            continue
        if buf is not None:
            yield buf, count
        buf, count = line, 1
    if buf is not None:
        yield buf, count


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, dst = sys.argv[1], sys.argv[2]

    text = open(src).read()

    # The well-pin tokens only ever occur as <instance>:<pin> on X lines -- the
    # audit below proves it rather than assuming it.
    stray = [
        (n, ln) for n, ln in enumerate(text.splitlines(), 1)
        if any(p in ln for p in WELL_PINS)
        and not ln[:1].upper() in ("X", "+")
    ]
    if stray:
        print("warning: well pins outside instance lines, not rewritten:")
        for n, ln in stray[:10]:
            print(f"  {n}: {ln}")

    pat = re.compile(r"\b[A-Za-z0-9_<>/\[\]]+:(?:%s)\b" % "|".join(WELL_PINS))
    counts = Counter(m.group(0).rsplit(":", 1)[1] for m in pat.finditer(text))
    patched = pat.sub(WELL_TIE, text)

    with open(dst, "w") as f:
        f.write("* Well pins tied to %s by patch_dspf.py -- see that script for why.\n"
                "* Source: %s\n" % (WELL_TIE, src))
        f.write(patched)

    print(f"{src} -> {dst}")
    for pin in WELL_PINS:
        print(f"  {pin:6s} -> {WELL_TIE} : {counts.get(pin, 0)} pins")

    audit(dst)


def audit(path):
    """Report the top ports, and any instance pin that still connects nowhere."""
    subckt_ports, instances, connected = [], [], set()

    for line, _ in join_continuations(open(path)):
        s = line.strip()
        if not s or s.startswith("*"):
            continue
        head = s.split()[0].upper()
        if head == ".SUBCKT":
            subckt_ports = s.split()[2:]
            connected.update(subckt_ports)
        elif head.startswith("X"):
            toks = s.split()
            instances.append((toks[0], toks[-1], toks[1:-1]))
        elif head[:1] in ("R", "C"):
            # Rname n1 n2 value  /  Cname n1 n2 value
            connected.update(s.split()[1:3])

    floating = Counter()
    for inst, cell, pins in instances:
        for p in pins:
            if p not in connected and p != "0":
                floating[cell] += 1

    print()
    print(f"  top ports  : {len(subckt_ports)}")
    print(f"               {' '.join(subckt_ports)}")
    print(f"  instances  : {len(instances)}")
    if floating:
        print("  FLOATING instance pins remain:")
        for cell, n in floating.most_common():
            print(f"    {cell:28s} {n}")
        print("  -> Spectre will likely fail. Investigate before running.")
    else:
        print("  floating instance pins: none")


if __name__ == "__main__":
    main()
