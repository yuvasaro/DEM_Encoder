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

    with open("switching_block.v", "w") as f:
        f.write(sb_content + "\n")

    with open("tree_encoder.v", "w") as f:
        f.write(te_content + "\n")

    print(f"Generated switching_block.v and tree_encoder.v for {levels}-level encoder (k={k})")
