# High-speed DWA encoder

Transmission-gate DWA for 3-bit / 8-element, the same size as `dwa/`. The
medium-speed design in `dwa/` stays untouched; this is the comparison target,
not a replacement.

Reference: Lee, Li & Kuo, *High-speed Low-Complexity Implementation for Data
Weighted Averaging Algorithm*, 2002 IEEE Asia-Pacific Conference on ASIC
(APASIC), pp. 283-286, doi:10.1109/APASIC.2002.1031587 (254 transistors,
800 MHz post-layout in 0.25 um). **Only part of that paper applies here** --
see "What the paper assumes" below, which was worked out after the first draft
of this file and reverses its conclusion.

## What is built

| Block | Cells | On the output path? |
|---|---|---|
| balanced popcount -> 3-bit pointer adder -> flops | library | no |
| 3-stage barrel rotator | **24x `TMUX2`** (48 transistors) | yes, and nothing else is |

`therm_out[i] = therm_in[(i - shift) mod 8]`, with `shift` straight off the
pointer register. Because the selects come from a register they are stable
long before `therm_in` moves, so each gate is an already-open switch when data
arrives -- the preset condition both papers rely on, and the reason `TMUX2`
has no select inverter and no output buffer.

Files, in `syn/verilog/`:

- `tmux2.v` -- behavioural model of the hand-drawn cell, one RTL instance per
  schematic instance (3 instantiation sites x 8-iteration generate loops = 24)
- `rotator_hs.v` -- the three generate loops, 8 selectors each
- `dwa_encoder_hs.v` -- top level, same ports as `dwa_encoder`
- `dwa_encoder_hs_tb.v` -- runs both encoders on the same stimulus
- `dwa_hs.f` -- `xrun -f dwa_hs.f`

## What the paper assumes, and why most of it does not transfer

The paper's two headline replacements are:

| Conventional | Paper |
|---|---|
| adder updates the pointer | rotator updates eight `U_i` registers |
| decoder generates element selects | the `U_i + D` carry-outs *are* the selects |

Both exist to solve a problem this encoder does not have. The paper feeds a
sigma-delta DAC whose quantizer hands it a **binary** code `D`, so it must
decode `D` into eight element selects on the critical path. Hence the dynamic
carry look-ahead (Fig. 6) and the eight `U_i` registers that compress to seven
bits (its Section 2).

This encoder's input is already **thermometer**. Rotating the thermometer code
*is* the element selection -- there is no decode stage for a carry chain to
replace, and the state is a 3-bit pointer, already smaller than the paper's
compressed 7 bits. Transcribing the paper literally would mean adding a
popcount to the output path to manufacture the binary `D` it assumes, which is
strictly slower than what is here.

So:

- **Taken:** the transmission-gate rotator with preset selects. This is the
  paper's actual speed result, and the whole justification for `TMUX2`.
- **Dropped:** the carry-look-ahead element selection, the dynamic CLA, and
  the `8x3 -> 7x1` register simplification. Not applicable, as above.
- **Held in reserve:** rotation instead of addition for the pointer update.
  The 3-bit `shift + shift_inc` adder is off the output path -- it only has to
  meet setup at the next edge -- so it stays an adder. If the pointer update
  ever becomes the binding path, this is the knob to turn.

The paper's other trick, **`TMUX2` with an input tied to a rail as a logic
gate** (its Fig. 5: `A` selecting between `B` and GND is AND; between VDD and
`B` is OR), is not needed by the rotator but is worth remembering. It only
works because a full complementary TG passes both rails cleanly, which is
exactly why an NMOS-only pass transistor was never an option.

## Why 3 transmission gates beats a synthesized 8:1 mux

Measured at depth 3, 4 fF, `tt_pre`, 0.8 V (`tg/spectre/measure_tg.py`):

| chain | tpLH / tpHL | energy/edge |
|---|---|---|
| 3x `TMUX2` | 42.3 / 39.7 ps | **3.02 fJ** |
| 3x `HDBLVT20_MUXI2_V2_2` | 48.9 / 46.9 ps | 4.96 fJ |
| 3x `HDBLVT20_MUX2_2` | 77.9 / 70.2 ps | 5.00 fJ |

1.42x faster than static CMOS, 1.64x lower energy than the library's own TG
mux, and 2.5x smaller than it (4 devices vs 10).

## Verification

`python3 -I scripts/check_dwa_hs.py` transcribes both RTL descriptions and
proves them equivalent -- combinationally over all 8 shift values, and
sequentially over 50,000 random levels. Passes; usage spread 0.004% of mean.

`xrun -f dwa_hs.f` runs the same comparison in simulation via
`dwa_encoder_hs_tb.v`, which instantiates `dwa/syn/verilog/dwa_encoder.v`
read-only beside the DUT. **Passes** (7 Dec 2026, Xcelium 23.09-s003): 20,000
samples, no equivalence or conservation errors, usage spread 1 count in 10,015.

## Order of work

1. ~~RTL, checked against `dwa/` on the same vectors~~ -- done, Python and
   Xcelium agree.
2. Schematic: 24 `TMUX2`. The popcount, pointer adder and flops are off the
   output path and identical to `dwa/`, so they stay out of the comparison --
   see the layout notes in `docs/` (local, not committed) and `../tg/`.
3. Spectre on the rotator alone, against the same path extracted from
   `dwa/extraction`.
