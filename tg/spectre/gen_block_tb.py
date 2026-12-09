#!/usr/bin/env python3
"""Generate a Spectre bench for rotator_hs or splitter_hs.

    ./py gen_block_tb.py rotator_hs
    ./py gen_block_tb.py splitter_hs --cdl ../cells/splitter_hs.cdl

Reads the .SUBCKT line out of YOUR auCdl export and binds the instantiation to
it positionally, so a re-export that reorders the bus bits cannot silently
produce a wrong netlist -- the usual failure mode when a bench hard-codes a
port list.

WHAT THE BENCH CONTAINS

  A. The TG block at 1/2/4/8/16 fF, selects all high.
  B. A reference block of the SAME topology built from HDBLVT20_MUX2_2, at the
     same five loads. Built from the same connection table that drew the
     schematic, so the two differ in one thing only: the cell. This is the
     comparison the write-up rests on.
  C. and D. One copy of each at 4 fF on its own supply, for energy.
  E. The TG block with selects all LOW, to confirm the two legs match.

Loads are swept rather than fixed because a transmission gate has no drive
strength of its own -- its delay is almost all load, while a restoring gate's
is not. A single load point would flatter one side or the other depending on
which point you picked.
"""
import argparse
import importlib.util
import os
import pathlib
import re
import sys

LOADS = [1, 2, 4, 8, 16]            # fF
ENERGY_LOAD = 4                     # fF
_HERE = pathlib.Path(__file__).resolve().parent
_REPO = _HERE.parent.parent


def load_block(cell):
    spec = importlib.util.spec_from_file_location(
        "gen", _REPO / "scripts" / "gen_tg_schematics.py")
    gen = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(gen)
    blocks = {b.cell: b for b in (gen.build_rotator(), gen.build_splitter())}
    if cell not in blocks:
        sys.exit(f"unknown block {cell}; expected one of {sorted(blocks)}")
    return blocks[cell]


def subckt_ports(cdl, cell):
    """The .SUBCKT port list, in the order auCdl actually wrote it."""
    text, cur, lines = pathlib.Path(cdl).read_text(), "", []
    for ln in text.splitlines():
        ln = ln.rstrip()
        if ln.startswith("*") or not ln.strip():
            continue
        if ln.startswith("+"):
            cur += " " + ln[1:].strip()
        else:
            if cur:
                lines.append(cur)
            cur = ln
    if cur:
        lines.append(cur)
    for ln in lines:
        m = re.match(rf"\.SUBCKT\s+{re.escape(cell)}\s+(.*)", ln, re.I)
        if m:
            return m.group(1).split()
    sys.exit(f"no '.SUBCKT {cell}' line in {cdl} -- is that the right export?")


def classify(block):
    """Split the port list into data in, data out, selects and complements."""
    din, dout, sel, seln = [], [], [], []
    for name, direction in block.ports:
        base = name.split("<")[0]
        if base in ("VDD", "VSS"):
            continue
        if direction == "output":
            dout.append(base)
        elif base.startswith("sel") or base.startswith("shift"):
            (seln if base.endswith("_n") else sel).append(base)
        else:
            din.append(base)
    return din, dout, sel, seln


def sanitise(net):
    """s0<3> -> s0_3.  Spectre's native language rejects < and > in a name;
    only the SPICE-mode sections accept them. The angle brackets belong to the
    subcircuit's own ports and stay inside it."""
    return net.replace("<", "_").replace(">", "")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cell", choices=["rotator_hs", "splitter_hs"])
    ap.add_argument("--cdl")
    ap.add_argument("--out")
    ap.add_argument("--models-dir",
                    default="/tools/tools2/pdk/globalfoundry/22FDX-EXT/"
                            "V1.0_4.1/Models/Spectre/models")
    a = ap.parse_args()

    cell = a.cell
    cdl = a.cdl or f"../cells/{cell}.cdl"
    out = a.out or f"{cell}_tb.scs"
    if not os.path.exists(cdl):
        sys.exit(f"no netlist at {cdl}\n"
                 f"       Export it from Virtuoso: File -> Export -> CDL")

    block = load_block(cell)
    ports = subckt_ports(cdl, cell)

    # VDD and VSS must be PORTS, not .GLOBAL. The energy measurement puts one
    # copy on VDDA and another on VDDB so their currents can be integrated
    # separately; a global supply would wire every copy to the same node and
    # the two branches would be indistinguishable -- silently, with
    # plausible-looking numbers.
    for rail in ("VDD", "VSS"):
        if rail not in ports:
            sys.exit(
                f"{rail} is not in the .SUBCKT port list of {cell}.\n"
                f"       It was almost certainly declared .GLOBAL by the CDL\n"
                f"       Out form. Clear the 'Power Net Name' and 'Ground Net\n"
                f"       Name' fields and re-export, so the rails stay ports.\n"
                f"       ports found: {' '.join(ports)}")
    dinb, doutb, selb, selnb = classify(block)
    nbits = len([p for p in ports if p.startswith(dinb[0] + "<")])

    # ---- port -> bench net, for one copy -------------------------------
    def bind(port, tag, supply, sel_high):
        base = port.split("<")[0]
        idx = port.split("<")[1].rstrip(">") if "<" in port else None
        if base == "VDD":
            return supply
        if base == "VSS":
            return "VSS"
        if base in selb:
            return "SELH" if sel_high else "SELL"
        if base in selnb:
            return "SELL" if sel_high else "SELH"
        if base in doutb:
            return f"{tag}_o{idx}"
        return f"{tag}_i{idx}"

    # ---- table net -> bench net, for the reference copy ----------------
    def refnet(net, tag, sel_high):
        base = net.split("<")[0]
        idx = net.split("<")[1].rstrip(">") if "<" in net else None
        if net in ("VDD", "VSS"):
            return net
        if base in selb:
            return "SELH" if sel_high else "SELL"
        if base in selnb:
            return "SELL" if sel_high else "SELH"
        if base in doutb:
            return f"{tag}_o{idx}"
        if base in dinb:
            return f"{tag}_i{idx}"
        return f"{tag}_{sanitise(net)}"            # internal node

    L = []
    w = L.append

    w(f"// Spectre bench for {cell} -- GENERATED by gen_block_tb.py.")
    w(f"// Do not hand-edit; regenerate after any re-export.")
    w(f"//")
    w(f"// Driven by run_block.sh. Pre-layout, so section=tt_pre: the _pre /")
    w(f"// _post suffix in design_wrapper.lib.scs describes the EXTRACTION")
    w(f"// state, not the process corner, and there is no bare 'tt'. Choosing")
    w(f"// a _post section here would give cells with no parasitics at all.")
    w(f"//")
    w(f"// Port order was read from {cdl}:")
    w(f"//   .SUBCKT {cell} " + " ".join(ports))
    w("")
    w("simulator lang=spectre")
    w("global 0")
    w("")
    w("parameters vdd_val=0.8")
    w("")
    w("//" + "-" * 74)
    w("// 1. Device models. run_block.sh rewrites the section.")
    w("//" + "-" * 74)
    w(f'include "{a.models_dir}/design_wrapper.lib.scs" section=tt_pre')
    w("")
    w("//" + "-" * 74)
    w("// 2. Library cells, then the block's own export.")
    w("//")
    w("//    cells.prepped.lvs comes from dwa/spectre/prep_cell_netlist.py,")
    w("//    which strips the device subcircuits the PDK models already own --")
    w("//    Spectre treats a redefinition as a fatal SFE-3.")
    w("//")
    w("//    The block export is SELF-CONTAINED: auCdl descended into TMUX2,")
    w("//    so TMUX2 is defined inside it. Do NOT also include TMUX2.cdl.")
    w("//" + "-" * 74)
    w("simulator lang=spice")
    w('.include "cells.prepped.lvs"')
    w(f'.include "{cdl}"')
    w("simulator lang=spectre")
    w("")
    w("//" + "-" * 74)
    w("// 3. Supplies. Both wells sit on VSS -- HDBLVT20_TAPSS is the only")
    w("//    cell in the library that straps a well and it ties VNW_N and")
    w("//    VPW_P there. VDDA / VDDB carry one copy each so their current")
    w("//    can be integrated separately for energy.")
    w("//" + "-" * 74)
    w("Vvdd (VDD  0) vsource dc=vdd_val type=dc")
    w("Vvss (VSS  0) vsource dc=0       type=dc")
    w("Vdda (VDDA 0) vsource dc=vdd_val type=dc")
    w("Vddb (VDDB 0) vsource dc=vdd_val type=dc")
    w("")
    w("//" + "-" * 74)
    w("// 4. Stimulus.")
    w("//")
    w("//    The selects are STATIC. That is the architecture: both papers")
    w("//    preset the gates from a register before data arrives, so the")
    w("//    measured path is an already-open pass gate and nothing else.")
    w("//    Toggling them here would measure a different circuit.")
    w("//")
    w("//    Every data input moves together. Pre-layout there is no wire")
    w("//    coupling to make a neighbour pattern matter, and this keeps the")
    w("//    worst-case supply draw.")
    w("//" + "-" * 74)
    w("Vdin  (din  0) vsource type=pulse val0=0 val1=vdd_val delay=1n "
      "width=2n period=4n rise=20p fall=20p")
    w("Vselh (SELH 0) vsource dc=vdd_val type=dc")
    w("Vsell (SELL 0) vsource dc=0       type=dc")
    w("")

    def drivers(tag, supply):
        for i in range(nbits):
            w(f"XDRV_{tag}_{i} ({supply} VSS VSS VSS {tag}_i{i} din) "
              f"HDBLVT20_INV_1")

    def tg_copy(tag, supply, load, sel_high=True):
        drivers(tag, supply)
        nets = " ".join(bind(p, tag, supply, sel_high) for p in ports)
        w(f"X{tag} ({nets}) {cell}")
        for i in range(nbits):
            w(f"C{tag}_{i} ({tag}_o{i} 0) capacitor c={load}f")

    def ref_copy(tag, supply, load, sel_high=True):
        drivers(tag, supply)
        for name, _c, _r, A, B, S, _SN, Q in block.rows:
            # HDBLVT20_MUX2_2 is (VDD VSS VPW_P VNW_N X D0 D1 S) and S=0
            # selects D0 -- so D1 is the S=1 input, which is TMUX2's A.
            w(f"X{tag}_{name} ({supply} VSS VSS VSS "
              f"{refnet(Q, tag, sel_high)} {refnet(B, tag, sel_high)} "
              f"{refnet(A, tag, sel_high)} {refnet(S, tag, sel_high)}) "
              f"HDBLVT20_MUX2_2")
        for i in range(nbits):
            w(f"C{tag}_{i} ({tag}_o{i} 0) capacitor c={load}f")

    w("//" + "-" * 74)
    w("// 5a. The TG block, delay vs load. Selects all high.")
    w("//" + "-" * 74)
    for k, ld in enumerate(LOADS):
        w(f"// --- {ld} fF ---")
        tg_copy(f"tg{k}", "VDD", ld)
        w("")

    w("//" + "-" * 74)
    w(f"// 5b. Reference: the same topology in HDBLVT20_MUX2_2, the static")
    w(f"//     CMOS mux Design Compiler picks today. Same {len(block.rows)}")
    w("//     instances, same connectivity, same loads -- built from the same")
    w("//     table that drew the schematic. The only difference is the cell.")
    w("//" + "-" * 74)
    for k, ld in enumerate(LOADS):
        w(f"// --- {ld} fF ---")
        ref_copy(f"rf{k}", "VDD", ld)
        w("")

    w("//" + "-" * 74)
    w(f"// 5c/5d. Energy, {ENERGY_LOAD} fF, one copy per supply. Same drivers")
    w("//        and same loads in both, so those are a common term and the")
    w("//        difference between VDDA and VDDB is the cells themselves.")
    w("//" + "-" * 74)
    tg_copy("tge", "VDDA", ENERGY_LOAD)
    w("")
    ref_copy("rfe", "VDDB", ENERGY_LOAD)
    w("")

    w("//" + "-" * 74)
    w(f"// 5e. The TG block with selects all LOW -- the other leg of every")
    w("//     pass gate. Should match 5a's 4 fF point; if it does not, one")
    w("//     leg of the cell is weaker than the other.")
    w("//" + "-" * 74)
    tg_copy("tgb", "VDD", ENERGY_LOAD, sel_high=False)
    w("")

    w("//" + "-" * 74)
    w("// 6. Analyses.")
    w("//" + "-" * 74)
    w("simulatorOptions options temp=25 tnom=25")
    w("tranOp tran stop=10n errpreset=conservative")
    w("")
    w("saveOptions options save=selected")
    w("save din")
    tags = [f"tg{k}" for k in range(len(LOADS))] + \
           [f"rf{k}" for k in range(len(LOADS))] + ["tge", "rfe", "tgb"]
    for tg in tags:
        w(f"save " + " ".join(f"{tg}_o{i}" for i in range(nbits)))
        w(f"save {tg}_i0")
    w("save Vvdd:p Vdda:p Vddb:p")

    pathlib.Path(out).write_text("\n".join(L) + "\n")
    print(f"wrote {out}")
    print(f"  .SUBCKT {cell} has {len(ports)} ports, {nbits} data bits")
    print(f"  {len(LOADS)} TG copies + {len(LOADS)} MUX2_2 copies "
          f"+ 2 energy + 1 leg-check")
    print(f"  {len(block.rows)} cells per copy, "
          f"{len(block.rows) * (2 * len(LOADS) + 3)} total")


if __name__ == "__main__":
    sys.exit(main())
