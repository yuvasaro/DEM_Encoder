#!/usr/bin/env python3
"""Generate tg/skill/build_tg_blocks.il -- SKILL that draws both TG blocks.

The two schematics are 24 TMUX2 instances each with modulo-8 wiring that has
no visual pattern to eyeball. Rather than drawing them by hand, this emits a
flat connection table (one row per instance: name, column, row, and the net on
each of A B S SN Q) and a small SKILL driver that places and labels them.

Everything here is derived from the RTL that passed Xcelium on 7 Dec 2026:

    dwa_hs/syn/verilog/rotator_hs.v         -> rotator_hs
    tree_hs/syn/verilog/switching_block_hs.v
    tree_hs/syn/verilog/tree_encoder_hs.v   -> splitter_hs

and every table is re-simulated against that RTL's behaviour before being
written out, so a table that reaches the .il file is one that computes the
right function.

    python3 -I tg/gen_tg_schematics.py
"""
import pathlib
import random
import sys

# TMUX2 convention, from the auCdl .SUBCKT line:
#   .SUBCKT TMUX2 A B Q S SN VDD VNW_N VPW_P VSS
#   S high closes the A leg.  Both back-gates go to VSS (HDBLVT20_TAPSS).
PINS = ("A", "B", "S", "SN", "Q")


class Block:
    """A set of TMUX2 instances plus the port list of the schematic."""

    def __init__(self, cell, ports):
        self.cell = cell
        self.ports = ports          # [(name, direction)]
        self.rows = []              # [(name, col, row, A, B, S, SN, Q)]

    def add(self, name, col, row, a, b, s, sn, q):
        self.rows.append((name, col, row, a, b, s, sn, q))

    def eval(self, inputs, selects):
        """Evaluate the table as a netlist, to prove it computes the function.

        Instances are evaluated repeatedly until the net values stop changing,
        so the table's own ordering is not trusted."""
        net = dict(inputs)
        net.update(selects)
        for _ in range(len(self.rows) + 1):
            changed = False
            for _n, _c, _r, a, b, s, _sn, q in self.rows:
                if a in net and b in net and s in net:
                    v = net[a] if net[s] else net[b]
                    if net.get(q) != v:
                        net[q] = v
                        changed = True
            if not changed:
                break
        else:
            raise RuntimeError(f"{self.cell}: netlist did not settle")
        return net


# --------------------------------------------------------------------------
# rotator_hs: three barrel stages, rotating by 1, 2 and 4.
#   stage k, bit i:  A = in[(i - 2**k) mod 8], B = in[i], S = shift<k>
# --------------------------------------------------------------------------
def build_rotator():
    b = Block("rotator_hs", [
        ("data_in<7:0>",  "input"),
        ("shift<2:0>",    "input"),
        ("shift_n<2:0>",  "input"),
        ("data_out<7:0>", "output"),
        ("VDD",           "inputOutput"),
        ("VSS",           "inputOutput"),
    ])
    names = ["data_in", "s0", "s1", "data_out"]
    for k in range(3):
        src, dst = names[k], names[k + 1]
        for i in range(8):
            b.add(f"I_rot{k}_{i}", k, i,
                  f"{src}<{(i - 2**k) % 8}>", f"{src}<{i}>",
                  f"shift<{k}>", f"shift_n<{k}>", f"{dst}<{i}>")
    return b


# --------------------------------------------------------------------------
# splitter_hs: the Welz splitting network, 7 blocks over 3 layers.
#   switching_block_hs:  top[j] = sel ? in[2j]   : in[2j+1]
#                        bot[j] = sel ? in[2j+1] : in[2j]
# Leaf outputs are therm_out directly, per tree_encoder_hs.v's final assigns.
# --------------------------------------------------------------------------
TREE = [
    # (block, col, N, in_net,     top_net,     bot_net,     first_row)
    ("s3_1", 0, 8, "therm_in",   "s3_1_top",  "s3_1_bot",  0),
    ("s2_2", 1, 4, "s3_1_top",   "s2_2_top",  "s2_2_bot",  0),
    ("s2_1", 1, 4, "s3_1_bot",   "s2_1_top",  "s2_1_bot",  4),
    ("s1_4", 2, 2, "s2_2_top",   None,        None,        0),
    ("s1_3", 2, 2, "s2_2_bot",   None,        None,        2),
    ("s1_2", 2, 2, "s2_1_top",   None,        None,        4),
    ("s1_1", 2, 2, "s2_1_bot",   None,        None,        6),
]

# tree_encoder_hs.v: therm_out[0]=s1_1_bot, [1]=s1_1_top, [2]=s1_2_bot, ...
LEAF_OUT = {"s1_1": (1, 0), "s1_2": (3, 2), "s1_3": (5, 4), "s1_4": (7, 6)}


def build_splitter():
    ports = [("therm_in<7:0>", "input"), ("therm_out<7:0>", "output")]
    for blk, _c, _n, _i, _t, _b, _r in TREE:
        ports.append((f"sel_{blk}", "input"))
        ports.append((f"sel_{blk}_n", "input"))
    ports += [("VDD", "inputOutput"), ("VSS", "inputOutput")]

    b = Block("splitter_hs", ports)
    for blk, col, n, src, topnet, botnet, row0 in TREE:
        half = n // 2
        for j in range(half):
            if blk in LEAF_OUT:                      # leaf: Q is therm_out
                t_hi, t_lo = LEAF_OUT[blk]
                qt, qb = f"therm_out<{t_hi}>", f"therm_out<{t_lo}>"
            else:
                qt, qb = f"{topnet}<{j}>", f"{botnet}<{j}>"
            sel = f"sel_{blk}"
            # top[j] = sel ? in[2j] : in[2j+1]
            b.add(f"I_{blk}_t{j}", col, row0 + j,
                  f"{src}<{2*j}>", f"{src}<{2*j+1}>", sel, sel + "_n", qt)
            # bot[j] = sel ? in[2j+1] : in[2j]
            b.add(f"I_{blk}_b{j}", col, row0 + half + j,
                  f"{src}<{2*j+1}>", f"{src}<{2*j}>", sel, sel + "_n", qb)
    return b


# --------------------------------------------------------------------------
# Checks
# --------------------------------------------------------------------------
def port_bits(name):
    """data_in<7:0> -> {data_in<0>, ..., data_in<7>};  VDD -> {VDD}."""
    if "<" not in name:
        return {name}
    base, rng = name.split("<", 1)
    rng = rng.rstrip(">")
    if ":" not in rng:
        return {name}
    hi, lo = (int(x) for x in rng.split(":"))
    lo, hi = min(lo, hi), max(lo, hi)
    return {f"{base}<{i}>" for i in range(lo, hi + 1)}


def check_nets(b):
    """Every net must be a port bit or an instance output, and nothing may be
    driven twice. This is what catches a mistyped SN, which eval() cannot."""
    bad = []
    ports = set()
    for name, _d in b.ports:
        ports |= port_bits(name)

    driven = {}
    for row in b.rows:
        q = row[7]
        if q in driven:
            bad.append(f"net {q} driven by both {driven[q]} and {row[0]}")
        driven[q] = row[0]

    known = ports | set(driven)
    for row in b.rows:
        for pin, net in zip(PINS, (row[3], row[4], row[5], row[6], row[7])):
            if net not in known:
                bad.append(f"{row[0]}.{pin} -> {net}, which is neither a port "
                           f"bit nor an instance output")

    # a Q that is also a port bit must be an output or inout port
    for name, d in b.ports:
        if d == "input" and (port_bits(name) & set(driven)):
            bad.append(f"input port {name} is driven by an instance")

    for net in ("VDD", "VSS"):
        if net not in ports:
            bad.append(f"no {net} port")
    return bad


# --------------------------------------------------------------------------
# Function checks: evaluate the table against the RTL's behaviour.
# --------------------------------------------------------------------------
def check_rotator(b):
    rng, bad = random.Random(11), 0
    for shift in range(8):
        for _ in range(2000):
            t = [rng.randint(0, 1) for _ in range(8)]
            net = b.eval(
                {f"data_in<{i}>": t[i] for i in range(8)},
                {f"shift<{k}>": (shift >> k) & 1 for k in range(3)},
            )
            got = [net[f"data_out<{i}>"] for i in range(8)]
            want = [t[(i - shift) % 8] for i in range(8)]   # rotator_hs.v
            bad += got != want
    return bad


def split(x_in, sel):
    """switching_block_hs.v, as a function."""
    half = len(x_in) // 2
    top = [x_in[2*j] if sel else x_in[2*j+1] for j in range(half)]
    bot = [x_in[2*j+1] if sel else x_in[2*j] for j in range(half)]
    return top, bot


def check_splitter(b):
    rng, bad = random.Random(13), 0
    blocks = [t[0] for t in TREE]
    for _ in range(8000):
        t = [rng.randint(0, 1) for _ in range(8)]
        sels = {blk: rng.randint(0, 1) for blk in blocks}
        net = b.eval(
            {f"therm_in<{i}>": t[i] for i in range(8)},
            {f"sel_{blk}": v for blk, v in sels.items()},
        )
        got = [net[f"therm_out<{i}>"] for i in range(8)]

        # reference: tree_encoder_hs.v, evaluated by hand
        a_t, a_b = split(t, sels["s3_1"])
        b_t, b_b = split(a_t, sels["s2_2"])
        c_t, c_b = split(a_b, sels["s2_1"])
        d_t, d_b = split(b_t, sels["s1_4"])
        e_t, e_b = split(b_b, sels["s1_3"])
        f_t, f_b = split(c_t, sels["s1_2"])
        g_t, g_b = split(c_b, sels["s1_1"])
        want = [g_b[0], g_t[0], f_b[0], f_t[0], e_b[0], e_t[0], d_b[0], d_t[0]]
        bad += got != want
    return bad


# --------------------------------------------------------------------------
# SKILL emission
# --------------------------------------------------------------------------
def skill_table(b):
    out = [f'{b.cell}Table = list(']
    for name, col, row, a, bb, s, sn, q in b.rows:
        out.append(f'  list("{name}" {col} {row} '
                   f'"{a}" "{bb}" "{s}" "{sn}" "{q}")')
    out.append(')')
    return "\n".join(out)


def skill_nets(b):
    """Every net the finished schematic must contain."""
    nets = set()
    for row in b.rows:
        nets |= {row[3], row[4], row[5], row[6], row[7]}
    nets |= {"VDD", "VSS"}
    out = [f'{b.cell}Nets = list(']
    for n in sorted(nets):
        out.append(f'  "{n}"')
    out.append(')')
    return "\n".join(out)


def skill_ports(b):
    out = [f'{b.cell}Ports = list(']
    for name, direction in b.ports:
        out.append(f'  list("{name}" "{direction}")')
    out.append(')')
    return "\n".join(out)


DRIVER = r''';; ===========================================================================
;; Driver: places the instances, stubs and labels every pin, creates the
;; schematic pins, then checks and saves.
;;
;; Connectivity is BY LABEL, not by drawn wire. Two stubs carrying the same
;; label are the same net in Virtuoso, and the auCdl export reflects that.
;; This is deliberate: the stage-2 rotator wiring is eight wires that each
;; wrap around modulo 8, and drawing them would be unreadable and
;; unreviewable. Pin names like data_in<3> join the bus pin data_in<7:0>.
;; ===========================================================================

tgGrid     = 0.0625     ; schematic snap grid
tgStubLen  = 0.5        ; set per-symbol in tgBuildBlock; these are fallbacks
tgLabelH   = 0.0625     ; 0.0625 is invisible against a symbol of any size
tgColPitch = 4.0        ; multiples of symbol width
tgRowPitch = 1.6        ; multiples of symbol height

;; Centre of an instance's terminal, in cellview coordinates.
;;
;; Read from the MASTER's terminals, not from inst~>instTerms. A freshly
;; created instance has no instTerms until the connectivity engine runs, so
;; the lookup would find nothing at the moment we need it. And use equal(),
;; not ==: SKILL's == is identity/numeric comparison and cannot be trusted on
;; strings. Either mistake gives "symbol has no terminal named A" on a symbol
;; whose terminals are perfectly fine.
procedure( tgPinLoc( sym inst termName )
  let( (term fig)
    term = car(setof(x sym~>terminals equal(x~>name termName)))
    unless( term
      error(strcat("TMUX2 symbol has no terminal named %s -- it has: %L")
            termName sym~>terminals~>name) )
    fig = car(term~>pins)~>fig
    unless( fig error("terminal %s has no pin figure" termName) )
    dbTransformPoint(centerBox(fig~>bBox) inst~>transform)
  )
)

procedure( tgSnap( v ) tgGrid * round(v / tgGrid) )

;; Draw a stub outward from a pin and label it. Direction is taken from which
;; side of the symbol the pin sits on, so this works whatever the symbol looks
;; like.
procedure( tgStubLabel( cv sym inst termName netName )
  let( (p c dx dy end w)
    p  = tgPinLoc(sym inst termName)
    ;; Centre taken through the same transform as the pin, so the two are
    ;; always in the same frame.
    c  = dbTransformPoint(centerBox(sym~>bBox) inst~>transform)
    dx = xCoord(p) - xCoord(c)
    dy = yCoord(p) - yCoord(c)
    end = if( abs(dx) >= abs(dy)
            list( tgSnap(xCoord(p) + if(dx >= 0 tgStubLen -tgStubLen)) tgSnap(yCoord(p)) )
            list( tgSnap(xCoord(p)) tgSnap(yCoord(p) + if(dy >= 0 tgStubLen -tgStubLen)) ))
    w = car(schCreateWire(cv "draw" "full" list(p end) tgGrid tgGrid 0.0))
    schCreateWireLabel(cv w end netName "lowerCenter" "R0" "stick" tgLabelH nil)
    w
  )
)

procedure( tgBuildBlock( libName cellName table ports nets tmuxLib force )
  let( (cv sym sw sh inst x y pinMast dir n i rows pinPitch y0 found missing nm)

    unless( ddGetObj(tmuxLib)
      error(strcat("no library named '%s' in this cds.lib. Library Manager "
                   "shows the ones Virtuoso can see; pass the right name, or "
                   "create it with File -> New -> Library.") tmuxLib) )
    unless( ddGetObj(libName)
      error(strcat("no library named '%s' to write into. Create it with "
                   "File -> New -> Library, attached to the same techfile as "
                   "your standard cells.") libName) )
    sym = dbOpenCellViewByType(tmuxLib "TMUX2" "symbol" nil "r")
    unless( sym
      error(strcat("%s has no TMUX2/symbol. Draw the cell and its symbol "
                   "first, or pass the library that holds it as the second "
                   "argument to tgBuildAll.") tmuxLib) )
    sw = xCoord(upperRight(sym~>bBox)) - xCoord(lowerLeft(sym~>bBox))
    sh = yCoord(upperRight(sym~>bBox)) - yCoord(lowerLeft(sym~>bBox))

    ;; Stub length scaled to the symbol, so this works whatever size you drew
    ;; it. Snapped, or schCreateWire will refuse the off-grid endpoint.
    tgStubLen = max( tgGrid * 4 tgSnap( 0.25 * min(sw sh) ) )
    tgLabelH  = max( tgGrid     tgSnap( 0.18 * sh ) )

    ;; Never clobber a cellview silently -- you may have hand-edited it.
    when( ddGetObj(libName cellName "schematic") && !force
      error(strcat("%s/%s/schematic already exists. Delete it in the Library "
                   "Manager, or call tgBuildAll with force=t to overwrite.")
            libName cellName)
    )

    cv = dbOpenCellViewByType(libName cellName "schematic" "schematic" "w")
    unless( cv error("cannot create %s/%s/schematic" libName cellName) )

    foreach( row table
      x = tgSnap( nth(1 row) * tgColPitch * sw )
      y = tgSnap( nth(2 row) * tgRowPitch * sh )
      inst = dbCreateInst(cv sym car(row) list(x y) "R0" 1)
      tgStubLabel(cv sym inst "A"      nth(3 row))
      tgStubLabel(cv sym inst "B"      nth(4 row))
      tgStubLabel(cv sym inst "S"      nth(5 row))
      tgStubLabel(cv sym inst "SN"     nth(6 row))
      tgStubLabel(cv sym inst "Q"      nth(7 row))
      tgStubLabel(cv sym inst "VDD"    "VDD")
      ;; Both back-gates to VSS -- HDBLVT20_TAPSS ties VNW_N and VPW_P there.
      tgStubLabel(cv sym inst "VNW_N"  "VSS")
      tgStubLabel(cv sym inst "VPW_P"  "VSS")
      tgStubLabel(cv sym inst "VSS"    "VSS")
    )

    ;; Schematic pins, in a column to the left of the array and centred on
    ;; it, so the drawing stays roughly square however many ports there are.
    rows = 0
    foreach( row table when( nth(2 row) > rows rows = nth(2 row) ))
    rows = rows + 1
    pinPitch = max( tgRowPitch * sh  2.0 * tgLabelH )
    y0 = tgSnap( 0.5 * (rows - 1) * tgRowPitch * sh
                 - 0.5 * (length(ports) - 1) * pinPitch )
    i = 0
    foreach( p ports
      dir = cadr(p)
      n   = if( equal(dir "input") "ipin" if( equal(dir "output") "opin" "iopin" ))
      pinMast = dbOpenCellViewByType("basic" n "symbol" nil "r")
      unless( pinMast error("cannot open basic/%s/symbol" n) )
      schCreatePin(cv pinMast car(p) dir nil
                   list( tgSnap(-3.0 * sw) tgSnap(y0 + i * pinPitch) ) "R0")
      i = i + 1
    )

    schCheck(cv)
    dbSave(cv)

    ;; Read connectivity back. Labels are the only thing joining these
    ;; instances, so a label that failed to land is a missing net, not a
    ;; cosmetic problem -- and it would not show up until LVS.
    ;; A table, not member(): member's comparison semantics are the same
    ;; trap as == on strings. Table keys compare by value.
    found = makeTable("found" nil)
    foreach( nm cv~>nets~>name found[nm] = t )
    missing = setof(n nets !found[n])
    printf("  %s/%s: %d instances, %d pins, %d/%d expected nets\n"
           libName cellName length(table) length(ports)
           length(nets) - length(missing) length(nets))
    when( missing
      printf("  *** MISSING NETS: %L\n" missing)
      printf("  *** labels did not land -- do not netlist this\n") )
    dbClose(cv)
    !missing
  )
)

procedure( tgBuildAll( libName @optional tmuxLib force )
  ;; Do NOT write this as @optional (tmuxLib libName). SKILL evaluates an
  ;; optional default in the GLOBAL scope, where libName is unbound, so the
  ;; default comes out as the symbol `unbound` and dbOpenCellViewByType then
  ;; fails with "Invalid Library Id - unbound".
  unless( tmuxLib tmuxLib = libName )
  printf("Building TG blocks in library %s (TMUX2 from %s)\n" libName tmuxLib)
  tgBuildBlock(libName "rotator_hs"  rotator_hsTable  rotator_hsPorts
               rotator_hsNets  tmuxLib force)
  tgBuildBlock(libName "splitter_hs" splitter_hsTable splitter_hsPorts
               splitter_hsNets tmuxLib force)
  printf("Done. Open each, run Check and Save, then export auCdl.\n")
  t
)
'''


def main():
    rot, spl = build_rotator(), build_splitter()

    print(f"rotator_hs : {len(rot.rows)} instances, {len(rot.ports)} ports")
    print(f"splitter_hs: {len(spl.rows)} instances, {len(spl.ports)} ports")
    print()

    fail = 0
    for b, fn in ((rot, check_rotator), (spl, check_splitter)):
        errs = check_nets(b)
        print(f"{b.cell:12s} nets         "
              f"{'OK' if not errs else f'FAIL ({len(errs)})'}")
        for e in errs[:8]:
            print(f"               {e}")
        fail += len(errs)

        n = fn(b)
        print(f"{b.cell:12s} table == RTL  {'OK' if n == 0 else f'FAIL ({n})'}")
        fail += n
    if fail:
        print("\nnot writing the SKILL file")
        return 1

    out = pathlib.Path(__file__).resolve().parent / "skill" / "build_tg_blocks.il"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        ";; build_tg_blocks.il -- GENERATED by tg/gen_tg_schematics.py\n"
        ";; Do not edit. Regenerate instead; the generator re-verifies the\n"
        ";; tables below against the Verilog before writing them.\n"
        ";;\n"
        ";; In the CIW:\n"
        ";;     load(\"<repo>/tg/skill/build_tg_blocks.il\")\n"
        ";;     tgBuildAll(\"MY_TG_LIB\")\n"
        ";;\n"
        ";; TMUX2 pin names assumed: A B Q S SN VDD VNW_N VPW_P VSS\n"
        ";; If your symbol differs, fix the symbol -- tg/spectre/tmux2_tb.scs\n"
        ";; depends on this order too.\n\n"
        + skill_table(rot) + "\n\n" + skill_ports(rot) + "\n\n"
        + skill_nets(rot) + "\n\n"
        + skill_table(spl) + "\n\n" + skill_ports(spl) + "\n\n"
        + skill_nets(spl) + "\n\n"
        + DRIVER
    )
    print(f"\nwrote {out}  ({len(out.read_text().splitlines())} lines)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
