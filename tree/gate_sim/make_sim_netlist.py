#!/usr/bin/env python3
"""Derive a simulation netlist from the Innovus physical netlist.

WHY THIS EXISTS

../pnr/<design>.pnr.v is written by `saveNetlist -phys` and then rewritten by
../run_flow.sh for LVS.  Both of those make it unsimulatable:

  * -phys instantiates the physical-only cells -- HDBLVT20_TAPSS, the FILLs,
    the DCAPs and the boundary CAPs.  Those have a Verilog model in
    gf22nsdllogl20hdl116a.v, but it is an empty module with NO ports, so every
    pin on every one of those instances is an elaboration error:

        xmelab: *E,CUVPOM (../pnr/tree_encoder.pnr.v,2021|4): Port name 'VDD'
        of instance 'gate_tb.dut.TAPSS_2' is invalid or has multiple
        connections ...

  * tie_well_pins_to_vss() in ../run_flow.sh adds .VNW_N(VSS)/.VPW_P(VSS) to
    every HDBLVT20_* instance so v2lvs emits the bulk connections LVS wants.
    The simulation models have no such ports either.

  * strip_empty_standard_cell_defs() removes the empty leaf-cell module
    definitions Innovus writes.  That part is right -- without it the empty
    stubs would shadow the real library models and the whole design would
    simulate as a bag of unconnected wires -- but it is also what exposes the
    port mismatch above, because the physical cells now resolve against the
    library instead of against a local stub whose ports matched by
    construction.

The real fix is for Innovus to write a second, logical netlist:

    saveNetlist ${design}.sim.v -excludeLeafCell

which is now in ../pnr/outputGen.tcl.  This script produces the same thing
from the netlist you already have, so you can simulate without re-running P&R.

HOW IT DECIDES WHAT TO DROP

With --lib (the default is the library run_xcelium.sh elaborates against) the
answer is read off the models themselves: a cell whose model has no ports is
dropped instance and all, and any connection naming a port the model does not
declare is dropped.  That is exact, and it stays correct if the library ever
grows real supply ports.

Without a readable library it falls back to a rule: drop HDBLVT20_FILL*,
_DCAP*, _TAPSS and the boundary _CAP* cells, and strip VDD/VSS/VNW_N/VPW_P
from everything else.

Finally, if nothing references VDD or VSS any more, the two inout ports come
off the top-level module as well -- matching what a plain saveNetlist writes.
"""

import argparse
import os
import re
import sys

DEFAULT_LIB = ("/tools/tools2/pdk/globalfoundry/logic_synopsys/"
               "DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/"
               "6.01a/verilog/3.0/gf22nsdllogl20hdl116a.v")

PG_PINS = ("VDD", "VSS", "VNW_N", "VPW_P")

# Physical-only cells, used only when the library cannot be read.  TIE cells
# are deliberately not here: HDBLVT20_TIE* has a real output.
PHYSICAL_RE = re.compile(r"^HDBLVT20_(FILL|DCAP|TAPSS|CAP[TBLR])")

INSTANCE_RE = re.compile(
    r"^([ \t]*)(HDBLVT20_\w+)([ \t]+)(\S+)[ \t]*\(([^;]*?)\)[ \t]*;",
    re.MULTILINE | re.DOTALL)

CONNECTION_RE = re.compile(r"\.[ \t]*(\w+)[ \t]*\(([^)]*)\)")

MODULE_RE = re.compile(r"\bmodule[ \t\r\n]+(\w+)[ \t\r\n]*(?:\((.*?)\))?[ \t\r\n]*;",
                       re.DOTALL)


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.DOTALL)
    text = re.sub(r"//[^\n]*", "", text)
    return text


def active_text(text, defines):
    """Crude `ifdef evaluation.  Good enough for a cell library header."""
    out = []
    # stack entries: (this_branch_live, any_branch_taken, enclosing_live)
    stack = []
    for line in text.split("\n"):
        stripped = line.strip()
        live = all(frame[0] for frame in stack)
        m = re.match(r"`(ifdef|ifndef|elsif|else|endif)\b[ \t]*(\w+)?", stripped)
        if m:
            kind, name = m.group(1), m.group(2)
            if kind in ("ifdef", "ifndef"):
                cond = (name in defines) if kind == "ifdef" else (name not in defines)
                stack.append([cond and live, cond, live])
            elif kind == "elsif" and stack:
                frame = stack[-1]
                cond = name in defines
                frame[0] = cond and not frame[1] and frame[2]
                frame[1] = frame[1] or cond
            elif kind == "else" and stack:
                frame = stack[-1]
                frame[0] = (not frame[1]) and frame[2]
                frame[1] = True
            elif kind == "endif" and stack:
                stack.pop()
            out.append("")
            continue
        out.append(line if live else "")
    return "\n".join(out)


def port_names(port_blob):
    """Port identifiers from a module header, ANSI or not."""
    names = []
    depth = 0
    item = []
    for ch in port_blob:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if ch == "," and depth == 0:
            names.append("".join(item))
            item = []
        else:
            item.append(ch)
    names.append("".join(item))

    out = []
    for raw in names:
        # ".PIN(internal)" named-port style, or "input [3:0] PIN"
        m = re.match(r"[ \t\r\n]*\.[ \t]*(\w+)", raw)
        if m:
            out.append(m.group(1))
            continue
        ids = re.findall(r"\b\w+\b", re.sub(r"\[[^\]]*\]", " ", raw))
        if ids:
            out.append(ids[-1])
    return [p for p in out if p]


def read_library(path, defines):
    with open(path, "r", errors="replace") as fh:
        text = fh.read()
    text = active_text(strip_comments(text), defines)

    ports = {}
    ambiguous = set()
    for m in MODULE_RE.finditer(text):
        name = m.group(1)
        blob = m.group(2)
        found = [] if blob is None else port_names(blob)
        if name in ports and set(ports[name]) != set(found):
            ambiguous.add(name)
        ports[name] = found
    return ports, ambiguous


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("netlist", help="the Innovus netlist, e.g. ../pnr/tree_encoder.pnr.v")
    ap.add_argument("-o", "--out", required=True, help="simulation netlist to write")
    ap.add_argument("--lib", default=DEFAULT_LIB,
                    help="cell-library Verilog to read the real port lists from "
                         "(default: the library run_xcelium.sh elaborates against)")
    ap.add_argument("--define", action="append", default=[], metavar="NAME",
                    help="`define set while reading --lib; repeatable. Pass the "
                         "same ones you pass xrun, or the port lists will not match.")
    ap.add_argument("--no-lib", action="store_true",
                    help="skip the library and use the physical-cell rule instead")
    args = ap.parse_args()

    with open(args.netlist, "r") as fh:
        text = fh.read()

    lib = None
    if not args.no_lib:
        if os.path.isfile(args.lib):
            lib, ambiguous = read_library(args.lib, set(args.define))
            print(f"library : {args.lib}")
            print(f"          {len(lib)} module(s) read")
            if ambiguous:
                print(f"          WARNING: conflicting declarations for "
                      f"{len(ambiguous)} module(s), e.g. "
                      f"{', '.join(sorted(ambiguous)[:4])}")
                print("          pass --define for whatever guards them, or "
                      "--no-lib to use the rule instead")
        else:
            print(f"library : {args.lib}")
            print("          not readable here -- falling back to the "
                  "physical-cell rule")

    dropped = {}
    pins_removed = {}
    unknown = set()

    def rewrite(match):
        indent, cell, gap, inst, blob = match.groups()

        if lib is not None and cell in lib:
            known = set(lib[cell])
        elif lib is not None:
            unknown.add(cell)
            known = None
        else:
            known = None

        if known is not None and not known:
            dropped[cell] = dropped.get(cell, 0) + 1
            return ""
        if known is None and PHYSICAL_RE.match(cell):
            dropped[cell] = dropped.get(cell, 0) + 1
            return ""

        kept = []
        for conn in CONNECTION_RE.finditer(blob):
            pin, net = conn.group(1), conn.group(2).strip()
            if known is not None:
                drop = pin not in known
            else:
                drop = pin in PG_PINS
            if drop:
                pins_removed[pin] = pins_removed.get(pin, 0) + 1
                continue
            kept.append(f".{pin}({net})")

        if not kept:
            dropped[cell] = dropped.get(cell, 0) + 1
            return ""

        body = (",\n" + indent + "\t").join(kept)
        return f"{indent}{cell}{gap}{inst} (\n{indent}\t{body});"

    out = INSTANCE_RE.sub(rewrite, text)
    # the dropped instances leave blank lines behind
    out = re.sub(r"\n{3,}", "\n\n", out)

    # If no instance touches the supplies any more, take them off the top too,
    # so the module looks like one a plain saveNetlist would have written.
    body_start = out.find("// Internal wires")
    if body_start == -1:
        body_start = out.find("\n", out.find("module "))
    if not re.search(r"\((?:VDD|VSS)\)", out[body_start:]):
        out = re.sub(r",[ \t\r\n]*VDD[ \t]*,[ \t\r\n]*VSS[ \t]*\)", ")", out, count=1)
        out = re.sub(r"^[ \t]*inout[ \t]+(?:VDD|VSS)[ \t]*;[ \t]*\n", "", out,
                     flags=re.MULTILINE)
        supplies = "removed from the top-level module"
    else:
        supplies = "kept -- something still connects to them"

    banner = (
        "// Simulation netlist, generated by make_sim_netlist.py from\n"
        f"//   {args.netlist}\n"
        "// Physical-only instances and supply/well pins have been removed; the\n"
        "// header below is the one Innovus wrote and still says -phys. Do not\n"
        "// use this file for LVS -- that is what the .pnr.v is for.\n\n")

    with open(args.out, "w") as fh:
        fh.write(banner)
        fh.write(out)

    print(f"netlist : {args.netlist}")
    print(f"output  : {args.out}")
    if dropped:
        total = sum(dropped.values())
        print(f"dropped : {total} instance(s) with no simulation model")
        for cell in sorted(dropped):
            print(f"          {dropped[cell]:4d}  {cell}")
    else:
        print("dropped : nothing")
    if pins_removed:
        order = sorted(pins_removed, key=lambda p: -pins_removed[p])
        print("pins    : " + ", ".join(f"{p} x{pins_removed[p]}" for p in order))
    print(f"supplies: {supplies}")
    if unknown:
        print("WARNING : no model in the library for " +
              ", ".join(sorted(unknown)) +
              " -- left untouched, elaboration will tell you about it")

    remaining = len(INSTANCE_RE.findall(out))
    print(f"instances left: {remaining}")
    if remaining == 0:
        print("ERROR: every instance was dropped -- that cannot be right",
              file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
