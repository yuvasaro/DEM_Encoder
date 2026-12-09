#!/usr/bin/env python3
"""Build a cell netlist from the library's EXTRACTED cells instead of its
ideal LVS ones, so cell interiors carry parasitics too.

The DSPF from tree/extraction holds inter-cell routing only: Quantus was handed
DEF + LEF, and a LEF abstract has no geometry inside a cell, so it could not
have extracted intra-cell parasitics even in principle. The cells then came
from gf22nsdllogl20hdl116a.lvs, which is the LVS reference netlist -- ideal
transistors joined by ideal wires. Combined with a _post model section, which
tells the models the netlist already carries the parasitics, the cell interiors
end up with neither extracted nor estimated parasitics.

GlobalFoundries ships the extracted cells, so there is nothing to extract:

    .../6.01a/netlists/extracted/{fdsoitt,fdsoiff,fdsoiss}/HDBLVT20_<cell>.spx

Each .spx is a per-cell DSPF 1.3 written by StarRC, wrapped in a .subckt with
the same port list the .lvs uses. This writes a netlist that .includes only the
cells the design actually instantiates -- 18 files, not the library's 1463.

    ./py gen_extracted_cells.py tree_encoder.sim.dspf cells.extracted.lvs \\
        --dir .../netlists/extracted/fdsoitt --lib .../lvs/....lvs

THE PORT-ORDER GUARD is the point of --lib. A positional bind against the wrong
port order is the bug that made every output read 00000000, and it fails
silently. patch_dspf.py reorders each instance's pins into the order of the
file it is given, so if the .spx port order ever differs from the .lvs order
the patched DSPF would be wired for the wrong one. This refuses to write
anything in that case and says which cells disagree.
"""
import argparse
import os
import re
import sys

from patch_dspf import SUBCKT, join_continuations, library_ports

try:
    from prep_cell_netlist import names_defined_in
except Exception:                                    # pragma: no cover
    names_defined_in = None

INST = re.compile(r'^\s*[Xx]\S*\s+(.*)$')


def cells_used(dspf):
    """Cell names instantiated in the DSPF, by the last token of each X line."""
    used = {}
    with open(dspf, errors="replace") as fh:
        for line in join_continuations(fh):
            if line.lstrip().startswith("*"):
                continue
            m = INST.match(line)
            if not m:
                continue
            toks = m.group(1).split()
            if toks:
                used[toks[-1]] = used.get(toks[-1], 0) + 1
    return used


def spx_ports(path):
    """The .subckt port list of a per-cell .spx."""
    with open(path, errors="replace") as fh:
        for line in join_continuations(fh):
            m = SUBCKT.match(line)
            if m:
                return m.group(1), m.group(2).split()
    return None, None


def copy_subckts(lib, wanted):
    """The .subckt..ends blocks for `wanted`, verbatim from the library.

    Including the whole .lvs instead would redefine every cell the .spx files
    already define, plus the device subcircuits the PDK models own -- both
    fatal to Spectre as SFE-3.
    """
    want = {c.upper() for c in wanted}
    out, keep = [], False
    with open(lib, errors="replace") as fh:
        for line in fh:
            m = SUBCKT.match(line)
            if m:
                keep = m.group(1).upper() in want
            if keep:
                out.append(line.rstrip("\n"))
            if keep and re.match(r'^\s*\.?ends\b', line, re.I):
                keep = False
    return out


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("dspf", help="the patched DSPF (tree_encoder.sim.dspf)")
    ap.add_argument("out", help="netlist to write (cells.extracted.lvs)")
    ap.add_argument("--dir", required=True,
                    help="extracted/<corner> directory holding the .spx files")
    ap.add_argument("--lib", required=True,
                    help="the ideal .lvs, for the port-order guard")
    ap.add_argument("--models-dir",
                    default="/tools/tools2/pdk/globalfoundry/22FDX-EXT/"
                            "V1.0_4.1/Models/Spectre/models")
    ap.add_argument("--allow-missing", action="store_true",
                    help="fall back to the ideal .lvs for cells with no .spx, "
                         "instead of refusing")
    a = ap.parse_args()

    if not os.path.isdir(a.dir):
        sys.exit(f"no such directory: {a.dir}\n"
                 f"Expected one of the extracted/ corner directories.")

    used = cells_used(a.dspf)
    if not used:
        sys.exit(f"{a.dspf}: no X instance lines found. Is this the patched "
                 f"DSPF?")
    print(f"design      : {a.dspf}")
    print(f"cell types  : {len(used)}  ({sum(used.values())} instances)")
    print(f"extracted   : {a.dir}")

    lib = library_ports(a.lib)
    if not lib:
        sys.exit(f"{a.lib}: no subcircuits found; --lib must be the library "
                 f"netlist.")

    found, missing, mismatched = {}, [], []
    for cell in sorted(used):
        path = os.path.join(a.dir, f"{cell}.spx")
        if not os.path.isfile(path):
            missing.append(cell)
            continue
        name, ports = spx_ports(path)
        if ports is None:
            missing.append(cell)
            continue
        if name != cell:
            mismatched.append((cell, f".spx defines {name}"))
            continue
        want = lib.get(cell)
        if want is not None and [p.upper() for p in ports] != \
                                [p.upper() for p in want]:
            mismatched.append((cell,
                               f".spx {' '.join(ports)}  !=  "
                               f".lvs {' '.join(want)}"))
            continue
        found[cell] = path

    if mismatched:
        print()
        print("REFUSING TO WRITE -- port order differs from the .lvs:")
        for cell, why in mismatched:
            print(f"  {cell}: {why}")
        print()
        print("patch_dspf.py reordered each instance's pins into the .lvs")
        print("order. Re-run it with --lib pointing at the extracted cells so")
        print("the DSPF and the cell netlist agree, then run this again:")
        print(f"  cat {a.dir}/*.spx > /tmp/extracted_all.lvs")
        print(f"  ./py patch_dspf.py <raw.dspf> tree_encoder.sim.dspf "
              f"--lib /tmp/extracted_all.lvs")
        return 2

    if missing:
        print()
        print(f"no .spx for {len(missing)} cell type(s): {', '.join(missing)}")
        if not a.allow_missing:
            print("These would be left undefined. Re-run with --allow-missing")
            print("to take them from the ideal netlist instead.")
            return 2
        print("Taking these from the ideal netlist (no intra-cell "
              "parasitics for them).")

    # A .spx that defines a device subcircuit the PDK models also define is the
    # SFE-3 collision prep_cell_netlist.py exists to avoid. Check before the
    # 400-second run rather than after.
    if names_defined_in and os.path.isdir(a.models_dir):
        pdk = names_defined_in(a.models_dir)
        clashes = []
        for cell, path in found.items():
            with open(path, errors="replace") as fh:
                for line in join_continuations(fh):
                    m = SUBCKT.match(line)
                    if m and m.group(1) != cell and m.group(1) in pdk:
                        clashes.append((cell, m.group(1)))
        if clashes:
            print()
            print("REFUSING TO WRITE -- these .spx files redefine subcircuits")
            print("the PDK models own, which Spectre treats as a fatal SFE-3:")
            for cell, name in clashes:
                print(f"  {cell}.spx defines {name}")
            return 2
        print(f"collision check: clean against {len(pdk)} PDK subcircuit names")

    with open(a.out, "w") as f:
        # Its own first line, for the reason in prep_cell_netlist.py: Spectre
        # picks a language per file and these .spx files are SPICE syntax
        # (.subckt, .model), whatever the including file was set to.
        f.write("simulator lang=spice\n")
        f.write("* Extracted standard cells, generated by "
                "gen_extracted_cells.py -- do not edit.\n")
        f.write(f"* source   : {a.dir}\n")
        f.write(f"* design   : {a.dspf}\n")
        f.write(f"* cells    : {len(found)} of {len(used)} types used\n")
        f.write("*\n")
        f.write("* Each .spx is a per-cell DSPF from StarRC: the cell's own\n")
        f.write("* interior parasitics. The design DSPF supplies the routing\n")
        f.write("* between cells, so with a _post model section nothing is\n")
        f.write("* double-counted and nothing is dropped.\n")
        for cell in sorted(found):
            f.write(f'.include "{found[cell]}"\n')
        if missing and a.allow_missing:
            f.write("*\n* No .spx for the cells below, so their ideal\n")
            f.write("* definitions are copied here from\n")
            f.write(f"*   {a.lib}\n")
            f.write("* Only these -- including that whole file would redefine\n")
            f.write("* every cell above, which Spectre treats as a fatal\n")
            f.write("* SFE-3. They carry no intra-cell parasitics.\n")
            body = copy_subckts(a.lib, missing)
            if not body:
                sys.exit(f"{a.lib}: none of {', '.join(missing)} found there "
                         f"either, so they would be left undefined.")
            got = {m.group(1) for m in (SUBCKT.match(l) for l in body) if m}
            absent = [c for c in missing if c not in got]
            if absent:
                sys.exit(f"{a.lib}: no definition for {', '.join(absent)}.")
            for line in body:
                f.write(line + "\n")
        f.write("simulator lang=spectre\n")

    print()
    print(f"wrote       : {a.out}  ({len(found)} extracted cells)")
    for cell in sorted(found):
        print(f"  {cell:28s} x{used[cell]:<3d} {os.path.basename(found[cell])}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
