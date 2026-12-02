`timescale 1ns/1ps

module gate_tb;
  timeunit 1ns;
  timeprecision 1ps;

  localparam int WIDTH = 8;
  localparam int MAX_LEVEL = 8;
  // Clock period, from +clk_period_ps (default 10000 = 10 ns). This is a
  // function rather than a variable because SystemVerilog defines no order
  // between variable initialisers and initial blocks, and both the clock
  // generator and the stimulus need the value at time 0.
  //
  // 10 ns is a relaxed rate that leaves plenty of settling time. The design
  // is constrained at 1 ns in ../pnr/constraints/dwa_encoder.sdc, so
  // +clk_period_ps=1000 runs it at the rate it was actually built for.
  function automatic realtime clk_period();
    int ps;
    begin
      if (!$value$plusargs("clk_period_ps=%d", ps)) begin
        ps = 10000;
      end
      return ps * 1ps;
    end
  endfunction

  // Sample this FRACTION of a period before the falling edge that ends the
  // sample: the same logic state that edge would show, with settling margin.
  // A fraction and not an absolute time, so it follows the clock down to
  // 1 ns. dwa/spectre/sample_outputs.py uses the same number
  // (SAMPLE_MARGIN_FRAC there), so the two output files line up sample for
  // sample at either clock and either cycles_per_vector.
  localparam real SAMPLE_MARGIN_FRAC = 0.05;

  logic clk;
  logic reset;
  logic [WIDTH-1:0] therm_in;
  wire [WIDTH-1:0] therm_out;

  string sdf_file;
  string vector_file;
  string output_file;
  int max_cycles;
  int cycles_per_vector;
  int max_errors;
  int vector_fd;
  int output_fd;
  int errors;
  int cycle;
  int line_no;
  bit have_vectors;

  logic [2:0] ref_shift;
  logic [2:0] ref_shift_inc;

  dwa_encoder dut (
    .clk(clk),
    .reset(reset),
    .therm_in(therm_in),
    .therm_out(therm_out)
  );

  initial begin
    clk = 1'b0;
    forever #(clk_period()/2) clk = ~clk;
  end

  function automatic logic [WIDTH-1:0] level_to_therm(input int level);
    logic [WIDTH-1:0] value;
    int i;
    begin
      value = '0;
      for (i = 0; i < WIDTH; i++) begin
        value[i] = (level > i);
      end
      return value;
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

  function automatic logic [WIDTH-1:0] rotate_left(
    input logic [WIDTH-1:0] value,
    input logic [2:0] shift
  );
    begin
      case (shift)
        3'd0: rotate_left = value;
        3'd1: rotate_left = {value[6:0], value[7]};
        3'd2: rotate_left = {value[5:0], value[7:6]};
        3'd3: rotate_left = {value[4:0], value[7:5]};
        3'd4: rotate_left = {value[3:0], value[7:4]};
        3'd5: rotate_left = {value[2:0], value[7:3]};
        3'd6: rotate_left = {value[1:0], value[7:2]};
        default: rotate_left = {value[0], value[7:1]};
      endcase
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

  // A mismatch at sample 3 and a mismatch at sample 900000 are usually the
  // same bug. On a 1 M-sample stream, printing every one of them costs hours
  // of wall clock and buries the first failure, which is the one worth
  // reading. Stop at the cap instead. +max_errors=0 removes it.
  task automatic check_error_budget();
    begin
      if (max_errors != 0 && errors >= max_errors) begin
        $display("Reached +max_errors=%0d at cycle %0d; stopping here.",
                 max_errors, cycle);
        if (have_vectors) begin
          $fclose(vector_fd);
        end
        $fclose(output_fd);
        $fatal(1, "FAIL: DWA post-PnR gate simulation found %0d error(s) in the first %0d cycle(s)",
               errors, cycle);
      end
    end
  endtask

  task automatic apply_and_sample(input int input_level);
    logic [WIDTH-1:0] expected;
    begin
      if (input_level < 0 || input_level > MAX_LEVEL) begin
        $display("ERROR: input level %0d is outside supported range 0..%0d",
                 input_level, MAX_LEVEL);
        errors++;
        check_error_budget();
        return;
      end

      @(negedge clk);
      therm_in = level_to_therm(input_level);

      #(clk_period() * (1.0 - SAMPLE_MARGIN_FRAC));
      expected = rotate_left(therm_in, ref_shift);
      $fdisplay(output_fd, "%0d %0d %08b %08b", cycle, input_level, therm_in, therm_out);

      if (therm_out !== expected) begin
        $display("ERROR cycle=%0d input=%0d therm_in=%08b shift=%0d expected=%08b actual=%08b",
                 cycle, input_level, therm_in, ref_shift, expected, therm_out);
        errors++;
        check_error_budget();
      end

      cycle++;

      // cycles_per_vector == 1 is the DWA algorithm's real rate: one modulator
      // sample per clock, the pointer advancing by inc and staying there. The
      // loop's own @(negedge clk) is then the next sample's apply edge.
      //
      // cycles_per_vector == 2 holds the input across a SECOND posedge, which
      // is what this testbench did before the plusarg existed. The pointer then
      // moves 2*inc per sample, and any level where that is 0 mod 8 lands back
      // where it started -- levels 4 and 8 on an 8-wide DWA. Self-consistent
      // (ref_shift advances twice too) but not the real rate, and it flattens
      // the energy-vs-level curve. Pass +cycles_per_vector=2 only to reproduce
      // an old run.
      if (cycles_per_vector == 2) begin
        @(negedge clk);
      end
    end
  endtask

  assign ref_shift_inc = count_ones(therm_in) % WIDTH;

  always_ff @(posedge clk) begin
    if (reset) begin
      ref_shift <= 3'd0;
    end else if (ref_shift_inc != 3'd0) begin
      ref_shift <= ref_shift + ref_shift_inc;
    end
  end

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
      $dumpfile("waves/dwa_gate.vcd");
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
    therm_in = '0;

    if (!$value$plusargs("cycles=%d", max_cycles)) begin
      max_cycles = 128;
    end

    if (!$value$plusargs("cycles_per_vector=%d", cycles_per_vector)) begin
      cycles_per_vector = 1;
    end
    if (cycles_per_vector != 1 && cycles_per_vector != 2) begin
      $fatal(1, "+cycles_per_vector must be 1 or 2, got %0d", cycles_per_vector);
    end

    if (!$value$plusargs("max_errors=%d", max_errors)) begin
      max_errors = 20;
    end
    if (max_errors < 0) begin
      $fatal(1, "+max_errors must be >= 0, got %0d", max_errors);
    end
    $display("clock period = %0t  (sampled %0t before the closing edge)",
             clk_period(), clk_period() * SAMPLE_MARGIN_FRAC);
    $display("cycles_per_vector = %0d clock period(s) per sample",
             cycles_per_vector);
    if (max_errors == 0) begin
      $display("max_errors = 0: every mismatch will be reported");
    end else begin
      $display("max_errors = %0d: the run stops after that many mismatches",
               max_errors);
    end

    if (!$value$plusargs("out=%s", output_file)) begin
      output_file = "outputs/dwa_gate_outputs.txt";
    end

    output_fd = $fopen(output_file, "w");
    if (output_fd == 0) begin
      $fatal(1, "Could not open output file: %s", output_file);
    end
    $fdisplay(output_fd, "# cycle input_level therm_in therm_out");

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
      $display("PASS: DWA post-PnR gate simulation completed %0d cycles", cycle);
      $finish;
    end

    $fatal(1, "FAIL: DWA post-PnR gate simulation found %0d error(s)", errors);
  end
endmodule
