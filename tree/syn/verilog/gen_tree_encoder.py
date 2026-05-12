import sys
import math


def generate_switching_block(default_k):
    lines = []
    lines.append("// Medium-Speed Switching Block")
    lines.append("")
    lines.append("module switching_block(clk, reset, x_in, x_out_top, x_out_bot);")
    lines.append("")
    lines.append(f"  parameter k = {default_k}; // column number: input is k+1 bits, output is k bits")
    lines.append("")
    lines.append("  input clk;")
    lines.append("  input reset;")
    lines.append("  input [k:0] x_in;")
    lines.append("")
    lines.append("  output [k-1:0] x_out_top;")
    lines.append("  output [k-1:0] x_out_bot;")
    lines.append("")
    lines.append("  wire odd;")
    lines.append("  wire q;")
    lines.append("  wire q_b;")
    lines.append("  wire lsb_top;")
    lines.append("  wire lsb_bot;")
    lines.append("")
    lines.append("  assign odd = x_in[1] ^ x_in[0];")
    lines.append("")
    lines.append("  assign lsb_top = odd ? q : x_in[1];")
    lines.append("  assign lsb_bot = odd ? q_b : x_in[1];")
    lines.append("")
    lines.append("  generate")
    lines.append("    if (k == 1) begin")
    lines.append("      assign x_out_top = lsb_top;")
    lines.append("      assign x_out_bot = lsb_bot;")
    lines.append("    end else begin")
    lines.append("      assign x_out_top = {x_in[k:2], lsb_top};")
    lines.append("      assign x_out_bot = {x_in[k:2], lsb_bot};")
    lines.append("    end")
    lines.append("  endgenerate")
    lines.append("")
    lines.append("  sequencing_logic sequencing_logic_inst(")
    lines.append("    .clk(clk),")
    lines.append("    .reset(reset),")
    lines.append("    .odd(odd),")
    lines.append("    .q(q),")
    lines.append("    .q_b(q_b)")
    lines.append("  );")
    lines.append("")
    lines.append("endmodule")
    return "\n".join(lines)


def generate_tree_encoder(levels):
    k = int(math.log2(levels - 1))
    width = levels - 1  # = 2**k

    lines = []
    lines.append("// Tree DEM Encoder Top Level")
    lines.append("")
    lines.append("module tree_encoder(clk, reset, bin_in, therm_out);")
    lines.append("")
    lines.append("  input clk;")
    lines.append("  input reset;")
    lines.append(f"  input [{k}:0] bin_in;")
    lines.append(f"  output [{width - 1}:0] therm_out;")
    lines.append("")

    # Wire declarations grouped by layer (outermost to innermost).
    # Each layer l block outputs l bits [l-1:0]
    for l in range(k, 0, -1):
        n_blocks = 2 ** (k - l)
        out_msb = l - 1  # output is l bits: [l-1:0]
        lines.append(f"  // Layer {l} outputs ({l} bits each)")
        for j in range(n_blocks):
            r = n_blocks - j  # row number: top = highest
            lines.append(f"  wire [{out_msb}:0] s{l}_{r}_top, s{l}_{r}_bot;")
        lines.append("")

    # Instantiations grouped by layer.
    # Root block uses .k(k-1) because bin_in is already extra-LSB encoded (k+1 bits)
    # Every other layer follows: layer l uses .k(l-1).
    for l in range(k, 0, -1):
        n_blocks = 2 ** (k - l)
        lines.append(f"  // Layer {l}")
        for j in range(n_blocks):
            r = n_blocks - j  # row number

            if l == k:
                # Root block: bin_in is already in extra-LSB format
                x_in = "bin_in"
            else:
                parent_n = 2 ** (k - (l + 1))
                parent_j = j // 2
                parent_r = parent_n - parent_j
                if j % 2 == 0:
                    x_in = f"s{l + 1}_{parent_r}_top"
                else:
                    x_in = f"s{l + 1}_{parent_r}_bot"

            lines.append(f"  switching_block #(.k({l})) s{l}_{r}(")
            lines.append(f"    .clk(clk),")
            lines.append(f"    .reset(reset),")
            lines.append(f"    .x_in({x_in}),")
            lines.append(f"    .x_out_top(s{l}_{r}_top),")
            lines.append(f"    .x_out_bot(s{l}_{r}_bot)")
            lines.append(f"  );")
            lines.append("")

    # Layer-1 outputs are now 1 bit each, so therm_out is a direct assignment.
    lines.append("  // Assign therm_out to outputs of rightmost switching blocks")
    n_leaf_blocks = 2 ** (k - 1)
    for j in range(n_leaf_blocks):
        r = n_leaf_blocks - j
        base = 2 * j
        lines.append(f"  assign therm_out[{base}] = s1_{r}_top;")
        lines.append(f"  assign therm_out[{base + 1}] = s1_{r}_bot;")

    lines.append("")
    lines.append("endmodule")
    return "\n".join(lines)


def generate_testbench(levels):
    k = int(math.log2(levels - 1))
    width = levels - 1
    block_names = []
    for l in range(k, 0, -1):
        n_blocks = 2 ** (k - l)
        for j in range(n_blocks):
            r = n_blocks - j
            block_names.append((l, r, j))

    lines = []
    lines.append("// DEM Encoder Testbench")
    lines.append("`timescale 1ns / 1ps")
    lines.append("")
    lines.append("module encoder_tb;")
    lines.append("")
    lines.append(f"  parameter lvl = {levels};")
    lines.append(f"  parameter k = {k};")
    lines.append("  parameter T = 10;")
    lines.append("")
    lines.append("  reg clk;")
    lines.append("  reg reset;")
    lines.append(f"  reg [{k}:0] bin_value;")
    lines.append(f"  wire [{k}:0] bin_in;")
    lines.append(f"  wire [{width - 1}:0] therm_out;")
    lines.append(f"  wire [{width - 1}:0] expected_therm_out;")
    for l, r, _ in block_names:
        lines.append(f"  reg ref_s{l}_{r}_q;")
        lines.append(f"  wire ref_s{l}_{r}_odd;")
        lines.append(f"  wire [{l - 1}:0] ref_s{l}_{r}_top;")
        lines.append(f"  wire [{l - 1}:0] ref_s{l}_{r}_bot;")
    lines.append("")
    lines.append("  tree_encoder tree_encoder_inst(")
    lines.append("    .clk(clk),")
    lines.append("    .reset(reset),")
    lines.append("    .bin_in(bin_in),")
    lines.append("    .therm_out(therm_out)")
    lines.append("  );")
    lines.append("")
    lines.append("  function [k:0] bin_to_extra_lsb;")
    lines.append("    input [k:0] bin;")
    lines.append("    begin")
    lines.append("      if (bin[k])")
    lines.append("        bin_to_extra_lsb = {{k{1'b1}}, 1'b1};")
    lines.append("      else")
    lines.append("        bin_to_extra_lsb = {bin[k-1:0], 1'b0};")
    lines.append("    end")
    lines.append("  endfunction")
    lines.append("")
    lines.append(f"  function [{k}:0] count_ones;")
    lines.append(f"    input [{width - 1}:0] value;")
    lines.append("    integer j;")
    lines.append("    begin")
    lines.append("      count_ones = 0;")
    lines.append(f"      for (j = 0; j < {width}; j = j + 1)")
    lines.append("        count_ones = count_ones + value[j];")
    lines.append("    end")
    lines.append("  endfunction")
    lines.append("")
    lines.append("  assign bin_in = bin_to_extra_lsb(bin_value);")
    lines.append("")
    lines.append("  // Behavioral reference model for the generated tree.")
    for l, r, j in block_names:
        if l == k:
            x_in = "bin_in"
        else:
            parent_n = 2 ** (k - (l + 1))
            parent_j = j // 2
            parent_r = parent_n - parent_j
            if j % 2 == 0:
                x_in = f"ref_s{l + 1}_{parent_r}_top"
            else:
                x_in = f"ref_s{l + 1}_{parent_r}_bot"

        lsb_top = f"(ref_s{l}_{r}_odd ? ref_s{l}_{r}_q : {x_in}[1])"
        lsb_bot = f"(ref_s{l}_{r}_odd ? !ref_s{l}_{r}_q : {x_in}[1])"
        lines.append(f"  assign ref_s{l}_{r}_odd = {x_in}[1] ^ {x_in}[0];")
        if l == 1:
            lines.append(f"  assign ref_s{l}_{r}_top = {lsb_top};")
            lines.append(f"  assign ref_s{l}_{r}_bot = {lsb_bot};")
        else:
            lines.append(f"  assign ref_s{l}_{r}_top = {{{x_in}[{l}:2], {lsb_top}}};")
            lines.append(f"  assign ref_s{l}_{r}_bot = {{{x_in}[{l}:2], {lsb_bot}}};")

    n_leaf_blocks = 2 ** (k - 1)
    for j in range(n_leaf_blocks):
        r = n_leaf_blocks - j
        base = 2 * j
        lines.append(f"  assign expected_therm_out[{base}] = ref_s1_{r}_top;")
        lines.append(f"  assign expected_therm_out[{base + 1}] = ref_s1_{r}_bot;")
    lines.append("")
    lines.append("  initial clk = 0;")
    lines.append("  always #(T/2) clk = ~clk;")
    lines.append("")
    lines.append("  integer i;")
    lines.append("")
    lines.append("  always @(posedge clk) begin")
    lines.append("    if (reset) begin")
    for l, r, _ in block_names:
        lines.append(f"      ref_s{l}_{r}_q <= 0;")
    lines.append("    end else begin")
    for l, r, _ in block_names:
        lines.append(f"      if (ref_s{l}_{r}_odd) ref_s{l}_{r}_q <= !ref_s{l}_{r}_q;")
    lines.append("    end")
    lines.append("  end")
    lines.append("")
    lines.append("  always @(negedge clk) begin")
    lines.append("    if (!reset && therm_out !== expected_therm_out) begin")
    lines.append("      $display(\"ERROR: input=%0d bin_in=%b expected=%b actual=%b\",")
    lines.append("               bin_value, bin_in, expected_therm_out, therm_out);")
    lines.append("      $finish;")
    lines.append("    end")
    lines.append("  end")
    lines.append("")
    lines.append("  initial begin")
    lines.append("    $dumpfile(\"encoder_tb.vcd\");")
    lines.append("    $dumpvars(0, encoder_tb);")
    lines.append("")
    lines.append("    reset = 1;")
    lines.append("    bin_value = 0;")
    for l, r, _ in block_names:
        lines.append(f"    ref_s{l}_{r}_q = 0;")
    lines.append("")
    lines.append("    #(T*2) reset = 0;")
    lines.append("    repeat (5) @(posedge clk);")
    lines.append("")
    lines.append(f"    for (i = 0; i <= {width}; i = i + 1) begin")
    lines.append("      bin_value = i;")
    lines.append("      #1;")
    lines.append("      if (therm_out !== expected_therm_out) begin")
    lines.append("        $display(\"ERROR: input=%0d bin_in=%b expected=%b actual=%b\",")
    lines.append("                 i, bin_in, expected_therm_out, therm_out);")
    lines.append("        $finish;")
    lines.append("      end")
    lines.append("      repeat (5) @(posedge clk);")
    lines.append("    end")
    lines.append("")
    lines.append("    $display(\"PASS: tested all %0d tree encoder levels\", lvl);")
    lines.append("    $finish;")
    lines.append("  end")
    lines.append("")
    lines.append("endmodule")
    return "\n".join(lines)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"Usage: python {sys.argv[0]} <num_levels>")
        sys.exit(1)

    levels = int(sys.argv[1])
    width = levels - 1

    if width <= 0 or (width & (width - 1)) != 0:
        print("Error: num_levels must be 2^k + 1 (e.g. 3, 5, 9, 17, 33, ...)")
        sys.exit(1)

    k = int(math.log2(width))

    sb_content = generate_switching_block(k)
    te_content = generate_tree_encoder(levels)
    tb_content = generate_testbench(levels)

    with open("switching_block.v", "w") as f:
        f.write(sb_content + "\n")

    with open("tree_encoder.v", "w") as f:
        f.write(te_content + "\n")

    with open("encoder_tb.v", "w") as f:
        f.write(tb_content + "\n")

    print(f"Generated switching_block.v, tree_encoder.v, and encoder_tb.v for {levels}-level encoder (k={k})")
