// Filelist for the high-speed DWA encoder RTL simulation.
//   xrun -f dwa_hs.f
//
// dwa_encoder.v is the medium-speed reference, read only, so the testbench can
// prove the two are equivalent. Nothing in dwa/ is modified.
//
// Xcelium wants a timescale directive on EVERY module or on none (xmelab
// CUMSTS). Only the testbench has one, so the default is set here rather than
// by editing each source -- dwa_encoder.v belongs to the medium-speed design
// and is not ours to touch.
-timescale 1ns/1ps

tmux2.v
rotator_hs.v
dwa_encoder_hs.v
../../../dwa/syn/verilog/dwa_encoder.v
dwa_encoder_hs_tb.v
