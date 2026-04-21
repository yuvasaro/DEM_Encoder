import sys
import math


def generate_dwa_encoder(levels):
    width = levels - 1
    k = int(math.log2(width))

    ones_count_width = k + 1
    shift_width = k

    lines = []
    lines.append("// DWA DEM Encoder Top Level")
    lines.append("")
    lines.append("module dwa_encoder(clk, reset, therm_in, therm_out);")
    lines.append("")
    lines.append("  input clk;")
    lines.append("  input reset;")
    lines.append(f"  input [{width - 1}:0] therm_in;")
    lines.append(f"  output [{width - 1}:0] therm_out;")
    lines.append("")
    lines.append(f"  wire [{ones_count_width - 1}:0] ones_count;")
    lines.append(f"  reg [{shift_width - 1}:0] shift;")
    lines.append("")
    lines.append("  // Decimal value of input")

    prefix = "  assign ones_count = "
    indent = " " * (len(prefix) - 2)
    items = [f"therm_in[{i}]" for i in range(width)]
    sum_lines = [f"{prefix}{items[0]} + {items[1]} "]
    for i in range(2, width, 2):
        if i + 1 < width:
            sum_lines.append(f"{indent}+ {items[i]} + {items[i + 1]}")
        else:
            sum_lines.append(f"{indent}+ {items[i]}")
    sum_lines[-1] = sum_lines[-1].rstrip() + ";"
    lines.extend(sum_lines)

    lines.append("")
    lines.append(f"  assign therm_out = (therm_in << shift) | (therm_in >> {width}-shift);")
    lines.append("    ")
    lines.append("  always @(posedge clk) begin")
    lines.append("    if (reset) shift <= 0;")
    lines.append("    else begin")
    lines.append("      shift <= shift + ones_count;")
    lines.append("    end")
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

    print(f"Generated dwa_encoder.v for {levels}-level encoder (k={int(math.log2(width))})")
