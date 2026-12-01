// ============================================================================
// Module Name: tb_pe
// Description: Standalone testbench for single Processing Element (pe.v).
//              Fully aligned with Xilinx Vivado XSim clock/signal timing.
// 
// Verifies:
// 1. Reset behavior (all outputs reset to zero).
// 2. Signed multiply-accumulate over multiple cycles (positive & negative).
// 3. Latched passthrough outputs (a_out, b_out match latched input values).
// ============================================================================

`timescale 1ns / 1ps

module tb_pe;

    // Clock and Reset Signals
    reg        clk;
    reg        reset;

    // Inputs to DUT (Device Under Test)
    reg  signed [7:0]  a_in;
    reg  signed [7:0]  b_in;

    // Outputs from DUT
    wire signed [7:0]  a_out;
    wire signed [7:0]  b_out;
    wire signed [19:0] acc_out;

    // Error Counter
    integer error_count = 0;

    // Instantiate the Processing Element DUT
    pe uut (
        .clk     (clk),
        .reset   (reset),
        .a_in    (a_in),
        .b_in    (b_in),
        .a_out   (a_out),
        .b_out   (b_out),
        .acc_out (acc_out)
    );

    // Clock Generation: 100 MHz clock (10 ns period -> 5 ns HIGH / 5 ns LOW)
    always #5 clk = ~clk;

    // Expected Tracking Registers for Verification
    reg signed [7:0]  expected_a_latched;
    reg signed [7:0]  expected_b_latched;
    reg signed [19:0] expected_acc;

    initial begin
        // File dump for visual waveform inspection (GTKWave / ModelSim / Vivado)
        $dumpfile("tb_pe.vcd");
        $dumpvars(0, tb_pe);

        // Initialize signals
        clk                  = 0;
        reset                = 1;
        a_in                 = 8'sd0;
        b_in                 = 8'sd0;
        expected_a_latched   = 8'sd0;
        expected_b_latched   = 8'sd0;
        expected_acc         = 20'sd0;

        $display("---------------------------------------------------------");
        $display(" STARTING PHASE 1: PROCESSING ELEMENT (PE) SIMULATION");
        $display("---------------------------------------------------------");

        // Step 1: Hold Reset active for 2 clock cycles
        #15;
        if (acc_out !== 20'sd0 || a_out !== 8'sd0 || b_out !== 8'sd0) begin
            $display("[FAIL] Reset check failed! acc_out=%d, a_out=%d, b_out=%d", acc_out, a_out, b_out);
            error_count = error_count + 1;
        end else begin
            $display("[PASS] Reset state verified successfully.");
        end

        // Step 2: Release Reset synchronously at falling edge of clock
        @(negedge clk);
        reset = 0;

        // --- Cycle 1: positive operands (3 * 4 = +12) ---
        // Drive inputs at negedge so they are stable before posedge clk
        a_in = 8'sd3; b_in = 8'sd4;
        expected_a_latched = a_in; expected_b_latched = b_in;
        expected_acc = expected_acc + (a_in * b_in); // Expected: 12

        @(posedge clk); #1; // Wait 1ns after clock edge for output settling
        $display("Cycle 1: a_in=%d, b_in=%d | acc_out=%d (Exp: %d) | a_out=%d, b_out=%d (Exp passthrough: %d, %d)", 
                 a_in, b_in, acc_out, expected_acc, a_out, b_out, expected_a_latched, expected_b_latched);
        if (acc_out !== expected_acc) begin
            $display("[FAIL] Cycle 1 MAC mismatch!"); error_count = error_count + 1;
        end
        if (a_out !== expected_a_latched || b_out !== expected_b_latched) begin
            $display("[FAIL] Cycle 1 passthrough register mismatch!"); error_count = error_count + 1;
        end

        // --- Cycle 2: mixed sign operands (-2 * 5 = -10) ---
        @(negedge clk);
        a_in = -8'sd2; b_in = 8'sd5;
        expected_a_latched = a_in; expected_b_latched = b_in;
        expected_acc = expected_acc + (a_in * b_in); // Expected: 12 + (-10) = 2

        @(posedge clk); #1;
        $display("Cycle 2: a_in=%d, b_in=%d | acc_out=%d (Exp: %d) | a_out=%d, b_out=%d (Exp passthrough: %d, %d)", 
                 a_in, b_in, acc_out, expected_acc, a_out, b_out, expected_a_latched, expected_b_latched);
        if (acc_out !== expected_acc) begin
            $display("[FAIL] Cycle 2 MAC mismatch!"); error_count = error_count + 1;
        end
        if (a_out !== expected_a_latched || b_out !== expected_b_latched) begin
            $display("[FAIL] Cycle 2 passthrough register mismatch!"); error_count = error_count + 1;
        end

        // --- Cycle 3: positive operands (7 * 8 = +56) ---
        @(negedge clk);
        a_in = 8'sd7; b_in = 8'sd8;
        expected_a_latched = a_in; expected_b_latched = b_in;
        expected_acc = expected_acc + (a_in * b_in); // Expected: 2 + 56 = 58

        @(posedge clk); #1;
        $display("Cycle 3: a_in=%d, b_in=%d | acc_out=%d (Exp: %d) | a_out=%d, b_out=%d (Exp passthrough: %d, %d)", 
                 a_in, b_in, acc_out, expected_acc, a_out, b_out, expected_a_latched, expected_b_latched);
        if (acc_out !== expected_acc) begin
            $display("[FAIL] Cycle 3 MAC mismatch!"); error_count = error_count + 1;
        end
        if (a_out !== expected_a_latched || b_out !== expected_b_latched) begin
            $display("[FAIL] Cycle 3 passthrough register mismatch!"); error_count = error_count + 1;
        end

        // --- Cycle 4: negative operands (-10 * -10 = +100) ---
        @(negedge clk);
        a_in = -8'sd10; b_in = -8'sd10;
        expected_a_latched = a_in; expected_b_latched = b_in;
        expected_acc = expected_acc + (a_in * b_in); // Expected: 58 + 100 = 158

        @(posedge clk); #1;
        $display("Cycle 4: a_in=%d, b_in=%d | acc_out=%d (Exp: %d) | a_out=%d, b_out=%d (Exp passthrough: %d, %d)", 
                 a_in, b_in, acc_out, expected_acc, a_out, b_out, expected_a_latched, expected_b_latched);
        if (acc_out !== expected_acc) begin
            $display("[FAIL] Cycle 4 MAC mismatch!"); error_count = error_count + 1;
        end
        if (a_out !== expected_a_latched || b_out !== expected_b_latched) begin
            $display("[FAIL] Cycle 4 passthrough register mismatch!"); error_count = error_count + 1;
        end

        // --- Cycle 5: Zero input hold cycle ---
        @(negedge clk);
        a_in = 8'sd0; b_in = 8'sd0;
        expected_a_latched = a_in; expected_b_latched = b_in;
        expected_acc = expected_acc + (a_in * b_in); // Expected: 158 + 0 = 158

        @(posedge clk); #1;
        $display("Cycle 5: a_in=%d, b_in=%d | acc_out=%d (Exp: %d) | a_out=%d, b_out=%d (Exp passthrough: %d, %d)", 
                 a_in, b_in, acc_out, expected_acc, a_out, b_out, expected_a_latched, expected_b_latched);
        if (acc_out !== expected_acc) begin
            $display("[FAIL] Cycle 5 MAC mismatch!"); error_count = error_count + 1;
        end
        if (a_out !== expected_a_latched || b_out !== expected_b_latched) begin
            $display("[FAIL] Cycle 5 passthrough register mismatch!"); error_count = error_count + 1;
        end

        // Final Summary
        $display("---------------------------------------------------------");
        if (error_count == 0) begin
            $display(" RESULT: ALL PHASE 1 TESTS PASSED SUCCESSFULLY! [0 ERRORS]");
        end else begin
            $display(" RESULT: PHASE 1 TEST FAILED WITH %d ERROR(S).", error_count);
        end
        $display("---------------------------------------------------------");

        $finish;
    end

endmodule
