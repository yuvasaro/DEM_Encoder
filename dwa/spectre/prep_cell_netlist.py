#!/usr/bin/env python3
"""Make the standard-cell LVS netlist safe to include alongside the PDK models.

gf22nsdllogl20hdl116a.lvs is written for Calibre, which needs every device
subcircuit defined in the one file. Spectre gets those same devices from the
PDK model wrapper, so including both is a redefinition and read-in dies:

  ERROR (SFE-3): Cannot create subcircuit definition `tdndsx' because a
  subcircuit with the same name has already been defined in line `110' of
  .../Models/Spectre/models/./././tdndsx.scs

This copies the .lvs with the colliding definitions removed. The collisions are
found by scanning the PDK model directory rather than hard-coded, so a PDK or
library update that adds another one is handled without editing this script.

The cell subcircuits -- the HDBLVT20_* ones the design actually instantiates --
are never touched, and neither is the original file.

  ./prep_cell_netlist.py <library.lvs> <out.scs> [--models-dir DIR]
                         [--drop NAME ...] [--keep NAME ...]
"""
import argparse
import os
import re
import sys

SUBCKT_START = re.compile(r'^\s*\.?subckt\s+(\S+)', re.I)
SUBCKT_END = re.compile(r'^\s*\.?ends\b', re.I)


def names_defined_in(models_dir):
    """Every subcircuit name the PDK models define, from *.scs under models_dir."""
    found = {}
    for root, _dirs, files in os.walk(models_dir):
        for fn in files:
            if not fn.endswith((".scs", ".lib.scs")):
                continue
            path = os.path.join(root, fn)
            try:
                with open(path, errors="replace") as fh:
                    for lineno, line in enumerate(fh, 1):
                        m = SUBCKT_START.match(line)
                        if m:
                            found.setdefault(m.group(1), f"{path}:{lineno}")
            except OSError:
                continue
    return found


PARAM_DECL = re.compile(r'^\s*\+?\s*parameters\s+(.*)$', re.I)
KV = re.compile(r'\b([A-Za-z_]\w*)\s*=')


def declared_params(path, wanted):
    """{subckt: {param names}} for the named subcircuits defined in `path`."""
    out, current = {}, None
    with open(path, errors="replace") as fh:
        for line in fh:
            m = SUBCKT_START.match(line)
            if m:
                current = m.group(1) if m.group(1) in wanted else None
                # parameters can sit on the subckt line itself
                if current:
                    out.setdefault(current, set()).update(
                        KV.findall(line.split(None, 2)[-1]))
                continue
            if current is None:
                continue
            if SUBCKT_END.match(line):
                current = None
                continue
            m = PARAM_DECL.match(line)
            if m:
                out.setdefault(current, set()).update(KV.findall(m.group(1)))
                out[current].update(
                    t for t in m.group(1).split() if t.isidentifier())
    return out


def check_params(lvs, pdk_names, pdk_files):
    """Warn where the .lvs passes a parameter the PDK subcircuit does not declare.

    This is the SFE-103 warning seen at read-in:
      Subcircuit parameter `cpp', defined for subcircuit `lvtnfet', has been
      ignored because it is invalid.
    Spectre drops the value silently after the first few lines, so the device
    runs on the PDK default instead. Catching it here makes that visible.
    """
    passed = {}
    with open(lvs, errors="replace") as fh:
        for line in fh:
            if not line[:1].upper() in ("M", "X", "D", "R", "C", "Q"):
                continue
            toks = line.split()
            hit = next((t for t in toks[1:] if t in pdk_names), None)
            if hit:
                passed.setdefault(hit, set()).update(KV.findall(line))

    if not passed:
        return
    decl = {}
    for name in passed:
        src = pdk_files.get(name, "").rsplit(":", 1)[0]
        if src:
            decl.update(declared_params(src, {name}))

    issues = []
    for name, used in sorted(passed.items()):
        known = decl.get(name)
        if known is None:
            continue
        extra = sorted(used - known)
        if extra:
            issues.append((name, extra, sorted(known)))
    if issues:
        print()
        print("  parameters the PDK does not declare (Spectre will warn "
              "SFE-103 and use its own defaults):")
        for name, extra, known in issues:
            print(f"    {name}: passed {', '.join(extra)}  "
                  f"| declared {', '.join(known) or '(none)'}")


def strip(src, dst, drop, note):
    """Copy src to dst without the subcircuit blocks named in `drop`."""
    removed, depth, current = [], 0, None
    kept_lines = dropped_lines = 0

    with open(src, errors="replace") as fin, open(dst, "w") as fout:
        # First line, before anything else. Spectre picks a netlist language
        # per file and takes the extension as a strong hint -- a .scs is read
        # as Spectre language however the including file set `simulator lang`,
        # and every .subckt in here then fails with SFE-679. Saying it outright
        # makes the file correct whatever it is called and wherever it is
        # included from. The caller's language is restored at the end.
        fout.write("simulator lang=spice\n")
        fout.write("* Generated by prep_cell_netlist.py -- do not edit.\n")
        fout.write(f"* Source: {src}\n")
        for line in note:
            fout.write(f"* {line}\n")
        fout.write("*\n")

        for line in fin:
            m = SUBCKT_START.match(line)
            if m and depth == 0:
                name = m.group(1)
                if name in drop:
                    current, depth = name, 1
                    removed.append(name)
                    dropped_lines += 1
                    continue
            if current is not None:
                dropped_lines += 1
                if SUBCKT_START.match(line):
                    depth += 1
                elif SUBCKT_END.match(line):
                    depth -= 1
                    if depth == 0:
                        current = None
                continue
            fout.write(line)
            kept_lines += 1

        fout.write("\nsimulator lang=spectre\n")

    if current is not None:
        sys.exit(f"{src}: subcircuit {current!r} never closed with .ends")
    return removed, kept_lines, dropped_lines


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("lvs")
    ap.add_argument("out")
    ap.add_argument("--models-dir", default=(
        "/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/Models/Spectre/models"))
    ap.add_argument("--drop", nargs="*", default=[],
                    help="also drop these, whatever the scan finds")
    ap.add_argument("--keep", nargs="*", default=[],
                    help="never drop these, even if the scan finds them")
    a = ap.parse_args()

    if not os.path.isfile(a.lvs):
        sys.exit(f"no such file: {a.lvs}")

    pdk = {}
    if os.path.isdir(a.models_dir):
        pdk = names_defined_in(a.models_dir)
        print(f"PDK models  : {len(pdk)} subcircuit names under {a.models_dir}")
    else:
        print(f"warning: no models directory at {a.models_dir}; "
              f"relying on --drop alone", file=sys.stderr)

    # Only names that actually appear in BOTH files collide.
    in_lvs = set()
    with open(a.lvs, errors="replace") as fh:
        for line in fh:
            m = SUBCKT_START.match(line)
            if m:
                in_lvs.add(m.group(1))

    drop = (in_lvs & set(pdk)) | (set(a.drop) & in_lvs)
    drop -= set(a.keep)

    note = [f"Removed {len(drop)} subcircuit definition(s) that the PDK models "
            f"also define:"] + [f"  {n:16s} PDK: {pdk.get(n, '(--drop)')}"
                                for n in sorted(drop)]
    removed, kept, dropped = strip(a.lvs, a.out, drop, note)

    print(f"cell netlist: {a.lvs}")
    print(f"  subcircuits defined : {len(in_lvs)}")
    print(f"  colliding with PDK  : {len(drop)}")
    for n in sorted(drop):
        print(f"    {n:16s} also in {pdk.get(n, '(--drop)')}")
    print(f"  -> {a.out}  ({kept} lines kept, {dropped} dropped)")
    if not drop:
        print("  nothing collided; the copy is identical apart from the header")

    if pdk:
        check_params(a.lvs, set(pdk), pdk)


if __name__ == "__main__":
    main()
