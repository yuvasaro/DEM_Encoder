// Filelist for the high-speed DWA encoder RTL simulation.
//   xrun -f dwa_hs.f
//
// dwa_encoder.v is the medium-speed reference, read only, so the testbench can
// prove the two are equivalent. Nothing in dwa/ is modified.
tmux2.v
rotator_hs.v
dwa_encoder_hs.v
../../../dwa/syn/verilog/dwa_encoder.v
dwa_encoder_hs_tb.v
