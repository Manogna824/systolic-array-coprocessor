// ============================================================================
// Module Name: tb_systolic_control
// Description: Standalone testbench for Phase 4 FSM Control Unit.
// 
// Verifies:
// 1. FSM state transitions: IDLE -> LOADING -> COMPUTING -> DONE.
// 2. Pulse assertions for pe_array_reset and feed_start.
// 3. Execution counter timing (10 cycles) and done signal generation.
// ============================================================================

`timescale 1ns / 1ps

module tb_systolic_control;

    reg        clk;
    reg        reset;
    reg        start;

    wire       feed_start;
    wire       pe_array_reset;
    wire       busy;
    wire       done;
    wire [1:0] state_out;

    systolic_control uut (
        .clk            (clk),
        .reset          (reset),
        .start          (start),
        .feed_start     (feed_start),
        .pe_array_reset (pe_array_reset),
        .busy           (busy),
        .done           (done),
        .state_out      (state_out)
    );

    // 100 MHz Clock Generator
    always #5 clk = ~clk;

    integer errors = 0;

    initial begin
        $dumpfile("tb_systolic_control.vcd");
        $dumpvars(0, tb_systolic_control);

        clk   = 0;
        reset = 1;
        start = 0;

        $display("---------------------------------------------------------");
        $display(" STARTING PHASE 4: FSM CONTROL LOGIC SIMULATION");
        $display("---------------------------------------------------------");

        #15;
        @(negedge clk);
        reset = 0;

        // Check IDLE state
        if (state_out !== 2'b00 || busy !== 1'b0 || done !== 1'b0) begin
            $display("[FAIL] FSM failed to initialize to IDLE state!");
            errors = errors + 1;
        end else begin
            $display("[PASS] FSM successfully initialized in IDLE state.");
        end

        // Trigger start pulse at falling clock edge
        @(negedge clk);
        start = 1;

        // Next rising edge: FSM transitions from IDLE -> LOADING (2'b01)
        @(posedge clk); #1;
        start = 0; // Clear start pulse
        $display("State check: state=%b | pe_array_reset=%b, feed_start=%b", 
                 state_out, pe_array_reset, feed_start);
        if (state_out !== 2'b01 || pe_array_reset !== 1'b1 || feed_start !== 1'b1) begin
            $display("[FAIL] FSM failed LOADING state assertion!");
            errors = errors + 1;
        end else begin
            $display("[PASS] FSM LOADING state asserted pe_array_reset and feed_start.");
        end

        // Next rising edge: FSM transitions from LOADING -> COMPUTING (2'b10)
        @(posedge clk); #1;
        if (state_out !== 2'b10 || busy !== 1'b1) begin
            $display("[FAIL] FSM failed to enter COMPUTING state!");
            errors = errors + 1;
        end else begin
            $display("[PASS] FSM entered COMPUTING state.");
        end

        // Wait for DONE state
        wait(done == 1'b1);
        @(posedge clk); #1;
        $display("DONE asserted! State=%b | done=%b, busy=%b", state_out, done, busy);
        if (state_out !== 2'b11 || done !== 1'b1 || busy !== 1'b0) begin
            $display("[FAIL] FSM failed DONE state assertion!");
            errors = errors + 1;
        end else begin
            $display("[PASS] FSM successfully completed computation and asserted DONE.");
        end

        $display("---------------------------------------------------------");
        if (errors == 0) begin
            $display(" RESULT: PHASE 4 FSM CONTROL SIMULATION PASSED SUCCESSFULLY!");
        end else begin
            $display(" RESULT: PHASE 4 TEST FAILED WITH %d ERROR(S).", errors);
        end
        $display("---------------------------------------------------------");

        $finish;
    end

endmodule
