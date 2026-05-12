import sys
import math


def generate_dwa_encoder(levels):
    width = levels - 1
    k = int(math.log2(width))

    ones_count_width = k + 1
    shift_width = k
    count_wires = []
    count_assigns = []
    count_terms = [(f"therm_in[{i}]", 1) for i in range(width)]
    count_level = 0

    while len(count_terms) > 1:
        next_terms = []
        for pair_index in range(0, len(count_terms), 2):
            left_name, left_width = count_terms[pair_index]
            right_name, right_width = count_terms[pair_index + 1]
            sum_width = max(left_width, right_width) + 1
            sum_name = f"count_l{count_level}_{pair_index // 2}"
            count_wires.append((sum_name, sum_width))
            count_assigns.append((sum_name, left_name, right_name))
            next_terms.append((sum_name, sum_width))
        count_terms = next_terms
        count_level += 1

    lines = []
    lines.append("// DWA DEM Encoder Top Level")
    lines.append("")
    lines.append("module dwa_encoder(clk, reset, therm_in, therm_out);")
    lines.append("")
    lines.append("  input clk;")
    lines.append("  input reset;")
    lines.append(f"  input [{width - 1}:0] therm_in;")
    lines.append(f"  output reg [{width - 1}:0] therm_out;")
    lines.append("")
    for count_name, count_width in count_wires:
        lines.append(f"  wire [{count_width - 1}:0] {count_name};")
    lines.append(f"  wire [{ones_count_width - 1}:0] ones_count;")
    lines.append(f"  wire [{shift_width - 1}:0] shift_inc;")
    lines.append(f"  reg [{shift_width - 1}:0] shift;")
    lines.append("")
    lines.append("  // Balanced popcount reduces adder depth and glitching versus a linear sum.")
    for sum_name, left_name, right_name in count_assigns:
        lines.append(f"  assign {sum_name} = {left_name} + {right_name};")
    lines.append(f"  assign ones_count = {count_terms[0][0]};")
    lines.append(f"  assign shift_inc = ones_count[{shift_width - 1}:0];")

    lines.append("")
    lines.append("  always @(*) begin")
    lines.append("    case (shift)")
    for shift in range(width - 1):
        if shift == 0:
            rotated = "therm_in"
        elif shift == 1:
            rotated = f"{{therm_in[{width - 2}:0], therm_in[{width - 1}]}}"
        else:
            rotated = f"{{therm_in[{width - shift - 1}:0], therm_in[{width - 1}:{width - shift}]}}"
        lines.append(f"      {shift_width}'d{shift}: therm_out = {rotated};")
    lines.append(f"      default: therm_out = {{therm_in[0], therm_in[{width - 1}:1]}};")
    lines.append("    endcase")
    lines.append("  end")
    lines.append("    ")
    lines.append("  always @(posedge clk) begin")
    lines.append("    if (reset) shift <= 0;")
    lines.append("    else begin")
    lines.append(f"      if (shift_inc != {shift_width}'d0) shift <= shift + shift_inc;")
    lines.append("    end")
    lines.append("  end")
    lines.append("")
    lines.append("endmodule")

    return "\n".join(lines)


def generate_testbench(levels):
    width = levels - 1
    k = int(math.log2(width))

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
    lines.append(f"  reg [{k}:0] bin_in;")
    lines.append(f"  wire [{width - 1}:0] therm_in;")
    lines.append(f"  wire [{width - 1}:0] therm_out;")
    lines.append(f"  wire [{width - 1}:0] expected_therm_out;")
    lines.append(f"  wire [{k}:0] therm_in_ones;")
    lines.append(f"  wire [{k - 1}:0] ref_shift_inc;")
    lines.append(f"  reg [{k - 1}:0] ref_shift;")
    lines.append("")
    lines.append("  dwa_encoder dwa_encoder_inst(")
    lines.append("    .clk(clk),")
    lines.append("    .reset(reset),")
    lines.append("    .therm_in(therm_in),")
    lines.append("    .therm_out(therm_out)")
    lines.append("  );")
    lines.append("")
    lines.append(f"  function [{width - 1}:0] bin_to_therm;")
    lines.append("    input [k:0] bin;")
    lines.append("    integer j;")
    lines.append("    begin")
    lines.append(f"      for (j = 0; j < {width}; j = j + 1) begin")
    lines.append("        if (bin > j)")
    lines.append("          bin_to_therm[j] = 1'b1;")
    lines.append("        else")
    lines.append("          bin_to_therm[j] = 1'b0;")
    lines.append("      end")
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
    lines.append(f"  function [{width - 1}:0] rotate_left;")
    lines.append(f"    input [{width - 1}:0] value;")
    lines.append(f"    input [{k - 1}:0] shift;")
    lines.append("    begin")
    lines.append("      case (shift)")
    for shift in range(width - 1):
        if shift == 0:
            rotated = "value"
        elif shift == 1:
            rotated = f"{{value[{width - 2}:0], value[{width - 1}]}}"
        else:
            rotated = f"{{value[{width - shift - 1}:0], value[{width - 1}:{width - shift}]}}"
        lines.append(f"        {k}'d{shift}: rotate_left = {rotated};")
    lines.append(f"        default: rotate_left = {{value[0], value[{width - 1}:1]}};")
    lines.append("      endcase")
    lines.append("    end")
    lines.append("  endfunction")
    lines.append("")
    lines.append("  assign therm_in = bin_to_therm(bin_in);")
    lines.append("  assign therm_in_ones = count_ones(therm_in);")
    lines.append("  assign ref_shift_inc = therm_in_ones[k-1:0];")
    lines.append("  assign expected_therm_out = rotate_left(therm_in, ref_shift);")
    lines.append("")
    lines.append("  initial clk = 0;")
    lines.append("  always #(T/2) clk = ~clk;")
    lines.append("")
    lines.append("  integer i;")
    lines.append("")
    lines.append("  always @(posedge clk) begin")
    lines.append("    if (reset)")
    lines.append("      ref_shift <= 0;")
    lines.append("    else if (ref_shift_inc != 0)")
    lines.append("      ref_shift <= ref_shift + ref_shift_inc;")
    lines.append("  end")
    lines.append("")
    lines.append("  always @(negedge clk) begin")
    lines.append("    if (!reset && therm_out !== expected_therm_out) begin")
    lines.append("      $display(\"ERROR: input=%0d therm_in=%b shift=%0d expected=%b actual=%b\",")
    lines.append("               bin_in, therm_in, ref_shift, expected_therm_out, therm_out);")
    lines.append("      $finish;")
    lines.append("    end")
    lines.append("  end")
    lines.append("")
    lines.append("  initial begin")
    lines.append("    $dumpfile(\"encoder_tb.vcd\");")
    lines.append("    $dumpvars(0, encoder_tb);")
    lines.append("")
    lines.append("    reset = 1;")
    lines.append("    bin_in = 0;")
    lines.append("    ref_shift = 0;")
    lines.append("")
    lines.append("    #(T*2) reset = 0;")
    lines.append("    repeat (5) @(posedge clk);")
    lines.append("")
    lines.append(f"    for (i = 0; i <= {width}; i = i + 1) begin")
    lines.append("      bin_in = i;")
    lines.append("      #1;")
    lines.append("      if (therm_out !== expected_therm_out) begin")
    lines.append("        $display(\"ERROR: input=%0d therm_in=%b shift=%0d expected=%b actual=%b\",")
    lines.append("                 i, therm_in, ref_shift, expected_therm_out, therm_out);")
    lines.append("        $finish;")
    lines.append("      end")
    lines.append("      repeat (5) @(posedge clk);")
    lines.append("    end")
    lines.append("")
    lines.append("    $display(\"PASS: tested all %0d DWA encoder levels\", lvl);")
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
        print("Error: num_levels must be 2^k + 1 (e.g. 9, 17, 33, 65, ...)")
        sys.exit(1)

    with open("dwa_encoder.v", "w") as f:
        f.write(generate_dwa_encoder(levels) + "\n")

    with open("encoder_tb.v", "w") as f:
        f.write(generate_testbench(levels) + "\n")

    print(f"Generated dwa_encoder.v and encoder_tb.v for {levels}-level encoder (k={int(math.log2(width))})")
