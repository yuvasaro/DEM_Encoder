// Filelist for the high-speed tree encoder RTL simulation.
//   xrun -f tree_hs.f
//
// Xcelium wants a timescale directive on EVERY module or on none (xmelab
// CUMSTS). Only the testbench has one, so the default is set here rather than
// repeating the directive at the top of every source.
-timescale 1ns/1ps

switching_block_hs.v
sequencing_logic.v
tree_encoder_hs.v
tree_encoder_hs_tb.v
