#!/usr/bin/env python3
"""Check that the DSPF wires each cell's pins in the library's port order.

Quantus writes an instance's connections in the order it got the pins from the
LEF. Spectre binds a subcircuit call POSITIONALLY against the `.subckt` line in
the library netlist. Nothing checks that those two orders agree, and when they
do not every cell in the design is silently miswired -- inputs land on outputs,
the design does not switch, and the supply current goes up.

The DSPF makes this checkable, because it names each connection after the pin
it belongs to:

    XU71 U71:A1 U71:A2 U71:B1 U71:B2 U71:VNW_N U71:VPW_P VDD VSS U71:X \\
         HDBLVT20_AOI22_0P5
         ^^^^^^ pin order as Quantus wrote it

So the pin sequence can be recovered and compared against the `.subckt` line.

  ./py check_port_order.py <dspf> <library.lvs>

Run it on tree/extraction/tree_encoder.dspf -- Quantus's output. That file has
already had its bus delimiters rewritten from [] to <> in place by
run_quantus.sh, which is fine: that touches net names, not pin names.

Do NOT run it on tree/spectre/tree_encoder.sim.dspf, the output of patch_dspf.py.
That one has the well pins already rewritten to VSS, which erases the names
this check reads.
"""
import re
import sys

SUBCKT = re.compile(r'^\s*\.?subckt\s+(\S+)\s*(.*)$', re.I)
GLOBALS = {"VDD", "VSS", "0", "GND"}


def join_continuations(path):
    buf = None
    with open(path, errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            if line.startswith("+"):
                buf = (buf or "") + " " + line[1:].strip()
                continue
            if buf is not None:
                yield buf
            buf = line
    if buf is not None:
        yield buf


def dspf_pin_orders(path):
    """-> {cell: [(pin_or_None, raw_connection)]} taken from the first instance."""
    orders, counts = {}, {}
    for line in join_continuations(path):
        s = line.strip()
        if not s or s[0] not in "Xx":
            continue
        toks = s.split()
        if len(toks) < 3:
            continue
        inst, cell, conns = toks[0][1:], toks[-1], toks[1:-1]
        counts[cell] = counts.get(cell, 0) + 1
        if cell in orders:
            continue
        seq = []
        for c in conns:
            if c.upper() in GLOBALS:
                seq.append((None, c))
            elif ":" in c:
                head, pin = c.rsplit(":", 1)
                seq.append((pin if head == inst else None, c))
            else:
                seq.append((None, c))
        orders[cell] = seq
    return orders, counts


def lvs_port_orders(path, wanted):
    out = {}
    for line in join_continuations(path):
        m = SUBCKT.match(line)
        if m and m.group(1) in wanted:
            out[m.group(1)] = m.group(2).split()
    return out


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    dspf, lvs = sys.argv[1], sys.argv[2]

    with open(dspf, errors="replace") as fh:
        if "patch_dspf.py" in fh.read(400):
            print("error: this is patch_dspf.py's output (tree_encoder.sim.dspf).\n"
                  "       It has the well pins already rewritten to VSS, which\n"
                  "       erases the names this check reads.\n"
                  "       Use Quantus's own output instead:\n"
                  "         ../extraction/tree_encoder.dspf\n"
                  "       Its bus delimiters having been rewritten in place by\n"
                  "       run_quantus.sh does not matter here.", file=sys.stderr)
            return 2

    orders, counts = dspf_pin_orders(dspf)
    if not orders:
        sys.exit(f"{dspf}: no instance lines found")
    ports = lvs_port_orders(lvs, set(orders))

    missing = sorted(set(orders) - set(ports))
    bad, checked, unverified = [], 0, 0

    for cell in sorted(orders):
        if cell not in ports:
            continue
        checked += 1
        seq, want = orders[cell], ports[cell]
        if len(seq) != len(want):
            bad.append((cell, counts[cell],
                        f"{len(seq)} connections vs {len(want)} ports",
                        [c for _, c in seq], want))
            continue
        diffs = []
        for i, ((pin, raw), port) in enumerate(zip(seq, want)):
            if pin is None:
                # a global net: it should sit where the library names a supply
                if raw.upper() in GLOBALS and port.upper() not in GLOBALS:
                    diffs.append(f"  {i}: net {raw} on port {port}")
                elif raw.upper() not in GLOBALS:
                    unverified += 1
            elif pin.upper() != port.upper():
                diffs.append(f"  {i}: DSPF pin {pin} vs library port {port}")
        if diffs:
            bad.append((cell, counts[cell], "pin order differs",
                        [c for _, c in seq], want, diffs))

    print(f"dspf    : {dspf}")
    print(f"library : {lvs}")
    print(f"cells   : {checked} checked, {sum(counts.values())} instances")
    if missing:
        print(f"  NOT DEFINED in the library ({len(missing)}): {', '.join(missing)}")

    if not bad:
        print("\nPin order matches for every cell. The DSPF and the library agree,")
        print("so positional binding is correct and this is not the fault.")
        return 0

    print(f"\n{len(bad)} cell type(s) wired in a different order:\n")
    for entry in bad:
        cell, n, why, got, want = entry[:5]
        print(f"  {cell}  ({n} instances) -- {why}")
        print(f"    DSPF    : {' '.join(got)}")
        print(f"    library : {' '.join(want)}")
        for d in (entry[5] if len(entry) > 5 else []):
            print(f"  {d}")
        print()
    print("Every instance of these cells is miswired. Fix the order before")
    print("reading anything into the simulation result.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
