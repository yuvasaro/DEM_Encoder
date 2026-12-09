#!/usr/bin/env python3
"""Check the testbench's XDUT line against the DSPF's .SUBCKT port order.

The DUT is instantiated POSITIONALLY -- the testbench cannot use the DSPF's own
port names, because Spectre's native language rejects < and > in an identifier,
so therm_out<7> is connected as tout7. Positional binding means the order is
the only thing that holds the two together, and nothing in Spectre will
complain if a re-extraction reorders the ports: the netlist elaborates, the
transient runs, and the outputs are quietly wrong. The DWA flow lost a run to
exactly that, with therm_out flat at 200/200 mismatches.

So compare the two orders directly. The DSPF names are mapped to the
testbench's spelling by rule:

    clk, reset, VDD, VSS   unchanged
    bin_in<i>              -> bin<i>
    therm_out<i>           -> tout<i>

    ./py check_tb_ports.py tree_encoder.sim.dspf tree_encoder_tb.scs

Exit status is 0 when they agree, 1 when they do not. run_spectre.sh runs this
after patch_dspf.py and stops the run on a mismatch.
"""
import argparse
import re
import sys

# DSPF base name -> testbench base name
RENAME = {"bin_in": "bin", "therm_out": "tout"}


def tb_name(port):
    """'therm_out<7>' -> 'tout7'. Unknown names pass through unchanged."""
    m = re.fullmatch(r'(\w+)[<\[](\d+)[>\]]', port)
    if m:
        base, idx = m.group(1), m.group(2)
        return RENAME.get(base, base) + idx
    return RENAME.get(port, port)


def dspf_ports(path, subckt=None):
    """The port list from the DSPF's .SUBCKT line, continuations joined."""
    buf, started = [], False
    with open(path, errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            if not started:
                if re.match(r'^\s*\.subckt\b', line, re.I):
                    started = True
                    buf.append(re.sub(r'^\s*\.subckt\s*', '', line, flags=re.I))
                continue
            if line.lstrip().startswith("+"):
                buf.append(line.lstrip()[1:])
            else:
                break
    if not started:
        sys.exit(f"{path}: no .SUBCKT line found. Is this a DSPF?")
    toks = " ".join(buf).split()
    name, ports = toks[0], toks[1:]
    if subckt and name.lower() != subckt.lower():
        sys.exit(f"{path}: .SUBCKT is {name}, expected {subckt}")
    return name, ports


def tb_nodes(path, inst="XDUT"):
    """The node list from the testbench's XDUT ( ... ) instantiation."""
    text = open(path, errors="replace").read()
    # join backslash continuations, drop // comments
    text = re.sub(r'\\\s*\n', ' ', text)
    text = re.sub(r'//[^\n]*', '', text)
    m = re.search(r'^\s*%s\s*\(([^)]*)\)\s*(\S+)' % re.escape(inst),
                  text, re.M)
    if not m:
        sys.exit(f"{path}: no '{inst} ( ... ) <subckt>' line found")
    return m.group(2), m.group(1).split()


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("dspf", help="the patched DSPF (tree_encoder.sim.dspf)")
    ap.add_argument("tb", help="the testbench (tree_encoder_tb.scs)")
    ap.add_argument("--inst", default="XDUT")
    a = ap.parse_args()

    sub, ports = dspf_ports(a.dspf)
    cell, nodes = tb_nodes(a.tb, a.inst)

    print(f"DSPF .SUBCKT   : {sub}  ({len(ports)} ports)")
    print(f"{a.inst} in {a.tb}: {cell}  ({len(nodes)} nodes)")

    if cell.lower() != sub.lower():
        print(f"\nMISMATCH: {a.inst} instantiates '{cell}' but the DSPF "
              f"defines '{sub}'.")
        return 1

    want = [tb_name(p) for p in ports]
    if want == nodes:
        print("port order matches.")
        return 0

    print(f"\nMISMATCH between the DSPF port order and the {a.inst} node order.")
    print("The DUT is bound positionally, so this run WOULD produce wrong")
    print("outputs with no error from Spectre.\n")
    print(f"  {'#':>3}  {'DSPF port':<16} {'expects':<10} {'XDUT has':<10}")
    for i in range(max(len(ports), len(nodes))):
        pv = ports[i] if i < len(ports) else "-"
        wv = want[i] if i < len(want) else "-"
        nv = nodes[i] if i < len(nodes) else "-"
        flag = "" if wv == nv else "   <--"
        print(f"  {i:>3}  {pv:<16} {wv:<10} {nv:<10}{flag}")
    print(f"\nFix: edit the {a.inst} line in {a.tb} so its nodes are, in order:")
    print("  " + " ".join(want))
    return 1


if __name__ == "__main__":
    sys.exit(main())
