#!/usr/bin/env python3
"""Make a Quantus DSPF simulatable: reorder cell pins, tie the wells, audit.

TWO problems, both fatal, both invisible until the outputs come out flat.

1. PIN ORDER. Quantus writes each instance's connections in the order it got
   the pins from the LEF. Spectre binds a subcircuit call POSITIONALLY against
   the `.subckt` line in the library netlist. For this library those orders
   disagree on the supply and well pins:

     DSPF    A1 A2 B1 B2 VNW_N VPW_P VDD   VSS   X
     library A1 A2 B1 B2 VDD   VSS   VPW_P VNW_N X

   so the cell's VDD port receives the well node and the cell is unpowered.
   The DSPF names every connection after its pin (`U71:A1`), so the right
   order can be rebuilt by name rather than guessed. That is what --lib does,
   and it is why --lib is not optional.

2. FLOATING WELLS. VNW_N and VPW_P are `physical_connection : device_layer`,
   never routed -- the TAPSS strap makes the connection in silicon. Quantus
   writes each as a dangling per-instance node that appears nowhere else, so
   every bulk terminal floats and Spectre has no DC path to ground. They are
   tied to VSS here, which is what the silicon does.

The original file is never modified.

  ./py patch_dspf.py <in.dspf> <out.dspf> --lib <library.lvs>
"""
import argparse
import re
import sys
from collections import Counter

WELL_PINS = ("VNW_N", "VPW_P")
WELL_TIE = "VSS"
GLOBALS = {"VDD", "VSS", "0", "GND"}
SUBCKT = re.compile(r'^\s*\.?subckt\s+(\S+)\s*(.*)$', re.I)


def join_continuations(lines):
    buf = None
    for raw in lines:
        line = raw.rstrip("\n")
        if line.startswith("+"):
            buf = (buf or "") + " " + line[1:].strip()
            continue
        if buf is not None:
            yield buf
        buf = line
    if buf is not None:
        yield buf


def library_ports(path):
    """-> {cell: [port, ...]} in the order Spectre will bind them."""
    out = {}
    with open(path, errors="replace") as fh:
        for line in join_continuations(fh):
            m = SUBCKT.match(line)
            if m:
                out[m.group(1)] = m.group(2).split()
    return out


def rebuild(inst, cell, conns, ports):
    """Reorder `conns` into `ports` order, by the pin names the DSPF encodes.

    Returns (nodes, note) or (None, reason).
    """
    by_pin, leftover = {}, []
    for c in conns:
        if ":" in c:
            head, pin = c.rsplit(":", 1)
            if head == inst:
                by_pin[pin.upper()] = c
                continue
        leftover.append(c)

    nodes, unresolved = [], []
    for port in ports:
        p = port.upper()
        if p in WELL_PINS:
            nodes.append(WELL_TIE)          # tied, whatever the DSPF said
        elif p in by_pin:
            nodes.append(by_pin[p])
        else:
            # a global net carries its own name, so match the port by name
            hit = next((c for c in leftover if c.upper() == p), None)
            if hit is None:
                unresolved.append(port)
                nodes.append(None)
            else:
                leftover.remove(hit)
                nodes.append(hit)

    if unresolved:
        return None, f"no connection for port(s) {', '.join(unresolved)}"
    extra = [c for c in leftover if c.upper() not in GLOBALS]
    if extra:
        return None, f"connections left over: {', '.join(extra)}"
    return nodes, None


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--lib", help="library .lvs, for the authoritative port order")
    ap.add_argument("--no-reorder", action="store_true",
                    help="only tie the wells; leave pin order as Quantus wrote it")
    a = ap.parse_args()

    ports = {}
    if a.lib:
        ports = library_ports(a.lib)
        print(f"library     : {a.lib}  ({len(ports)} subcircuits)")
    elif not a.no_reorder:
        sys.exit("error: --lib is required.\n"
                 "       Without the library's port order this cannot reorder the\n"
                 "       cell pins, and Quantus's LEF order does not match it --\n"
                 "       every cell ends up unpowered. Pass --no-reorder only if\n"
                 "       you have already confirmed the two orders agree with\n"
                 "       check_port_order.py.")

    out_lines, stats = [], Counter()
    failures, reordered_cells = [], {}

    with open(a.src, errors="replace") as fh:
        for line in join_continuations(fh):
            s = line.strip()
            if not s or s[0] not in "Xx":
                out_lines.append(line)
                continue
            toks = s.split()
            if len(toks) < 3:
                out_lines.append(line)
                continue
            inst, cell, conns = toks[0][1:], toks[-1], toks[1:-1]
            stats["instances"] += 1

            if cell not in ports:
                if ports:
                    failures.append((inst, cell, "not defined in the library"))
                # fall back to the old behaviour: tie the wells in place
                new = [WELL_TIE if (":" in c and c.rsplit(":", 1)[1].upper()
                                    in WELL_PINS) else c for c in conns]
                stats["wells_tied"] += sum(1 for o, n in zip(conns, new) if o != n)
                out_lines.append(f"{toks[0]} {' '.join(new)} {cell}")
                continue

            nodes, why = rebuild(inst, cell, conns, ports[cell])
            if nodes is None:
                failures.append((inst, cell, why))
                out_lines.append(line)
                continue

            if nodes != conns:
                stats["reordered"] += 1
                reordered_cells.setdefault(
                    cell, (list(conns), list(ports[cell])))
            stats["wells_tied"] += sum(1 for p in ports[cell]
                                       if p.upper() in WELL_PINS)
            out_lines.append(f"{toks[0]} {' '.join(nodes)} {cell}")

    with open(a.dst, "w") as f:
        f.write(f"* Rewritten by patch_dspf.py -- see that script for why.\n")
        f.write(f"* Source: {a.src}\n")
        if ports:
            f.write(f"* Pin order taken from {a.lib}\n")
        f.write(f"* Well pins ({', '.join(WELL_PINS)}) tied to {WELL_TIE}\n*\n")
        f.write("\n".join(out_lines) + "\n")

    print(f"{a.src} -> {a.dst}")
    print(f"  instances        : {stats['instances']}")
    print(f"  reordered        : {stats['reordered']}")
    print(f"  well pins tied   : {stats['wells_tied']}")

    for cell, (was, now) in sorted(reordered_cells.items()):
        print(f"    {cell}")
        print(f"      DSPF order    : {' '.join(was)}")
        print(f"      library order : {' '.join(now)}")

    if failures:
        print(f"\n  {len(failures)} instance(s) NOT rewritten:")
        for inst, cell, why in failures[:20]:
            print(f"    {inst} ({cell}): {why}")
        print("  These are still wired in Quantus's order. Fix before trusting"
              " the result.")

    audit(a.dst)
    return 1 if failures else 0


def audit(path):
    """Report the top ports, and any instance pin that connects nowhere."""
    subckt_ports, instances, connected = [], [], set()

    for line in join_continuations(open(path, errors="replace")):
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
            connected.update(s.split()[1:3])

    floating = Counter()
    for _inst, cell, pins in instances:
        for p in pins:
            if p not in connected and p != "0" and p.upper() not in GLOBALS:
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
    sys.exit(main())
