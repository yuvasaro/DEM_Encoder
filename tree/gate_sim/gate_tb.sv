`timescale 1ns/1ps

module gate_tb;
  timeunit 1ns;
  timeprecision 1ps;

  localparam int WIDTH = 8;
  localparam int MAX_LEVEL = 8;
  localparam time CLK_PERIOD = 10ns;

  logic clk;
  logic reset;
  logic [3:0] bin_in;
  wire [WIDTH-1:0] therm_out;

  string sdf_file;
  string vector_file;
  string output_file;
  int max_cycles;
  int vector_fd;
  int output_fd;
  int errors;
  int cycle;
  int line_no;
  bit have_vectors;

  tree_encoder dut (
    .clk(clk),
    .reset(reset),
    .bin_in(bin_in),
    .therm_out(therm_out)
  );

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD/2) clk = ~clk;
  end

  function automatic logic [3:0] level_to_bin_in(input int level);
    logic [3:0] bin;
    begin
      bin = level[3:0];
      if (bin[3]) begin
        return 4'b1111;
      end
      return {bin[2:0], 1'b0};
    end
  endfunction

  function automatic int count_ones(input logic [WIDTH-1:0] value);
    int i;
    begin
      count_ones = 0;
      for (i = 0; i < WIDTH; i++) begin
        count_ones += value[i];
      end
    end
  endfunction

  function automatic bit blank_or_comment(input string line);
    int i;
    byte ch;
    begin
      for (i = 0; i < line.len(); i++) begin
        ch = line.getc(i);
        if (ch == 8'd32 || ch == 8'd9 || ch == 8'd10 || ch == 8'd13) begin
          continue;
        end
        return (ch == 8'd35);
      end
      return 1'b1;
    end
  endfunction

  task automatic next_level(output bit valid, output int level);
    string line;
    int fields;
    begin
      valid = 1'b0;
      level = 0;

      if (!have_vectors) begin
        if (cycle < max_cycles) begin
          valid = 1'b1;
          level = cycle % (MAX_LEVEL + 1);
        end
        return;
      end

      while (!$feof(vector_fd)) begin
        void'($fgets(line, vector_fd));
        line_no++;
        if (blank_or_comment(line)) begin
          continue;
        end

        fields = $sscanf(line, "%d", level);
        if (fields == 1) begin
          valid = 1'b1;
          return;
        end

        $display("ERROR: could not parse %s line %0d: %s", vector_file, line_no, line);
        errors++;
        return;
      end
    end
  endtask

  task automatic apply_and_sample(input int input_level);
    int actual_ones;
    begin
      if (input_level < 0 || input_level > MAX_LEVEL) begin
        $display("ERROR: input level %0d is outside supported range 0..%0d",
                 input_level, MAX_LEVEL);
        errors++;
        return;
      end

      @(negedge clk);
      bin_in = level_to_bin_in(input_level);

      @(negedge clk);
      if (reset) begin
        return;
      end

      actual_ones = count_ones(therm_out);
      $fdisplay(output_fd, "%0d %0d %04b %08b", cycle, input_level, bin_in, therm_out);

      if (^therm_out === 1'bx) begin
        $display("ERROR cycle=%0d input=%0d bin_in=%04b actual=%08b contains X/Z",
                 cycle, input_level, bin_in, therm_out);
        errors++;
      end else if (actual_ones != input_level) begin
        $display("ERROR cycle=%0d input=%0d bin_in=%04b expected_ones=%0d actual_ones=%0d actual=%08b",
                 cycle, input_level, bin_in, input_level, actual_ones, therm_out);
        errors++;
      end

      cycle++;
    end
  endtask

  initial begin
    if ($value$plusargs("sdf=%s", sdf_file)) begin
      $display("Annotating SDF: %s", sdf_file);
      $sdf_annotate(sdf_file, dut, , , "MAXIMUM");
    end else begin
      $display("No SDF plusarg supplied; running zero-delay post-PnR netlist simulation.");
    end
  end

  initial begin
    if ($test$plusargs("waves")) begin
      $dumpfile("waves/tree_gate.vcd");
      $dumpvars(0, gate_tb);
    end
  end

  initial begin
    bit valid;
    int input_level;

    errors = 0;
    cycle = 0;
    line_no = 0;
    reset = 1'b1;
    bin_in = 4'd0;

    if (!$value$plusargs("cycles=%d", max_cycles)) begin
      max_cycles = 128;
    end

    if (!$value$plusargs("out=%s", output_file)) begin
      output_file = "outputs/tree_gate_outputs.txt";
    end

    output_fd = $fopen(output_file, "w");
    if (output_fd == 0) begin
      $fatal(1, "Could not open output file: %s", output_file);
    end
    $fdisplay(output_fd, "# cycle input_level bin_in therm_out");

    have_vectors = $value$plusargs("vectors=%s", vector_file);
    if (have_vectors) begin
      vector_fd = $fopen(vector_file, "r");
      if (vector_fd == 0) begin
        $fatal(1, "Could not open vector file: %s", vector_file);
      end
      $display("Reading input vectors from %s", vector_file);
    end else if (max_cycles <= 0) begin
      max_cycles = 128;
    end

    repeat (3) @(negedge clk);
    reset = 1'b0;
    repeat (2) @(negedge clk);

    forever begin
      if (have_vectors && max_cycles > 0 && cycle >= max_cycles) begin
        break;
      end
      next_level(valid, input_level);
      if (!valid) begin
        break;
      end
      apply_and_sample(input_level);
    end

    if (have_vectors) begin
      $fclose(vector_fd);
    end
    $fclose(output_fd);

    if (errors == 0) begin
      $display("PASS: tree post-PnR gate simulation completed %0d cycles", cycle);
      $finish;
    end

    $fatal(1, "FAIL: tree post-PnR gate simulation found %0d error(s)", errors);
  end
endmodule
