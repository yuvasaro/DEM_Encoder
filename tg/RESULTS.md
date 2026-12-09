# A7 results — transmission-gate blocks vs standard cells

Schematic-level Spectre, `tt_pre`, 0.8 V, 25 °C, pre-layout.
`./run_block.sh rotator_hs` and `./run_block.sh splitter_hs`, 9 Dec 2026.

Both blocks are 24 `TMUX2`. The reference in the same bench is the same 24
positions filled with `HDBLVT20_MUX2_2`, the static AOI mux Design Compiler
picks today — same topology, same drivers, same loads, so the only variable
is the cell.

## Why rotator_hs and splitter_hs give identical numbers

They are electrically the same network. Both are three layers of eight
selectors, every output is exactly three cells deep, and every internal node
has fanout exactly 2 (checked against the connection tables, not assumed).
The two differ only in **which** input reaches which output — and this bench
drives all eight inputs from one source, so the permutation has no electrical
effect at all.

That is not a limitation of the measurement: delay is set by the topology,
and the topology is identical by construction. The matching tables are a
structural confirmation that both schematics are what they should be.

## Delay vs load (worst of the eight output bits)

| load | TG tpLH | TG tpHL | MUX2_2 tpLH | MUX2_2 tpHL | TG/MUX |
|---:|---:|---:|---:|---:|---:|
| 1 fF | 50.82 ps | 42.30 ps | 81.03 ps | 76.38 ps | **0.627** |
| 2 fF | 57.20 | 47.74 | 83.79 | 78.40 | **0.683** |
| 4 fF | 69.21 | 58.15 | 88.39 | 81.76 | **0.783** |
| 8 fF | 92.40 | 78.63 | 96.38 | 87.68 | **0.959** |
| 16 fF | 138.53 | 119.77 | 111.28 | 98.86 | 1.245 |

Linear fit:

|  | slope | intrinsic |
|---|---:|---:|
| 24x TMUX2 | 5.83 ps/fF | 45.5 ps |
| 24x MUX2_2 | 1.99 ps/fF | 79.8 ps |

**Crossover at 8.95 fF.** The TG block is 1.6x faster at 1 fF and 1.25x
slower at 16 fF. The slope is 2.93x steeper because a transmission gate has no
drive strength — its delay is almost entirely load — while a restoring gate
mostly re-drives.

## Energy, 4 fF

| | total | per edge |
|---|---:|---:|
| 24x TMUX2 | 106.70 fJ | **21.34 fJ** |
| 24x MUX2_2 | 207.25 fJ | 41.45 fJ |

**1.94x lower.** Identical drivers and loads in both branches, so those are a
common term and the difference is the cells.

## Levels and symmetry

| | Vhigh | Vlow |
|---|---:|---:|
| TG, 4 fF | 0.8032 | −0.0035 |
| MUX2_2, 4 fF | 0.8182 | −0.0209 |

Full rail through three series pass gates — the complementary cell does what
it exists to do. An NMOS-only gate would have stopped a threshold short.

Leg symmetry at 4 fF: S=1 gives 69.21/58.15 ps, S=0 gives 69.21/58.15 ps,
spread **0.0 %**. The A and B legs are the same.

## What this means

**At 1 GHz, neither block is the bottleneck.** `dwa_encoder.sdc` sets
`clock_cycle 1`, so the period is 1000 ps. The worst TG case measured here is
138.5 ps, 14 % of the period, and the worst MUX2_2 case is 111.3 ps. Speed is
not what decides this at the current target.

So the case for the custom cell rests on the other two axes:

- **energy**, 1.94x lower, which holds at every load
- **area**, 4 devices per selector against 12 — 96 vs 288 transistors across
  the block

**The crossover will move DOWN after layout.** There is no wire capacitance in
these numbers. Wire load lands on every node, and in a TG chain the
intermediate nodes are part of the RC ladder rather than being re-driven, so
the TG side degrades faster than the reference. Treat 8.95 fF as an optimistic
upper bound and re-measure after PEX with `--section tt_post`.

## How big is 8.95 fF?

From the Liberty the synthesis flow links against
(`logic_synth_lvf/..._TT_0P80V_..._25C.lib.gz`, `capacitive_load_unit (1, pf)`):

| pin | capacitance |
|---|---:|
| `HDBLVT20_INV_1` A | 0.528 fF |
| `HDBLVT20_MUX2_2` D0 / D1 | 0.488 / 0.504 fF |
| `HDBLVT20_MUX2_2` S | 1.012 fF |

So the crossover is **17 inverter loads**, or 18 mux data inputs. As a device
size: `INV_1` is one NMOS plus one PMOS at W=0.240 µm, so 0.48 µm of gate
width for 0.528 fF, i.e. ~1.10 fF per µm (Cox ≈ 39 fF/µm² at L=28 nm, which
is about right for the node — the estimate is not wildly off). The crossover
is therefore roughly **8 µm of total gate width** on the load.

That is a large load for a logic net. A DAC unit element's switch pair could
reach it if the switches are wide, so this is worth checking rather than
assuming, but the TG block is not operating near the edge for anything that
looks like ordinary logic.

## Where the blocks actually run internally

Every internal node in both blocks has fanout exactly 2, so in the reference
block each one carries 2 x 0.488 = **0.98 fF**. The 1 fF column of the sweep
is therefore close to the real internal operating point of both designs, not
an artificially favourable corner — and that is where the TG block is
**1.6x faster**. The 4 and 16 fF columns describe the output stage driving
something external, nothing inside the block.

## A second, smaller win

Each select net drives 8 cells. In the reference that is 8 x 1.012 = 8.1 fF;
in the TG block each `TMUX2` presents one NMOS and one PMOS gate on S, about
0.53 fF, so ~4.2 fF. Roughly half the load on the flop that drives it. The
selects are static so this does not show up in the data-path delay, but it
does reduce the register's switching energy.

## Open question that decides it

What input capacitance does one DAC unit element present? Below ~9 fF — about
8 µm of gate width — the TG block wins on all three axes; above it, the win is
energy and area only.
