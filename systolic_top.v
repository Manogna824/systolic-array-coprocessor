// ============================================================================
// Module Name: systolic_top
// Description: Top-Level Integration of 4x4 Systolic Array Coprocessor.
// 
// Architecture:
// - FSM Control Unit  (systolic_control.v): Manages states (IDLE, LOADING, COMPUTING, DONE).
// - Matrix Feed Unit  (matrix_feed.v): Staggered shift registers for skewing.
// - 4x4 PE Array Grid (systolic_array_4x4.v): 16 PEs doing MAC computation.
// - Output Register   (matrix_c_out): Captures and holds final 16 x 20-bit results.
// ============================================================================

`timescale 1ns / 1ps

module systolic_top (
    input  wire        clk,          // System clock
    input  wire        reset,        // Synchronous active-high reset
    input  wire        start,        // Start trigger signal

    // Matrix Inputs (16 elements x 8 bits = 128 bits each)
    input  wire signed [127:0] matrix_a, // Packed Matrix A input (row-major)
    input  wire signed [127:0] matrix_b, // Packed Matrix B input (row-major)

    // Status Signals
    output wire        busy,         // High while coprocessor is computing
    output wire        done,         // Asserted high when C matrix result is ready

    // 4x4 Result Matrix C Output (16 elements x 20 bits = 320 bits)
    // Flat indexing: C[r][c] is at matrix_c_out[(r*4 + c)*20 +: 20]
    output reg  signed [319:0] matrix_c_out
);

    // Internal Control Signals
    wire        feed_start;
    wire        pe_array_reset;
    wire [1:0]  state_out;

    // Internal Skewed Interconnect Wires
    wire signed [31:0]  a_skewed_row;
    wire signed [31:0]  b_skewed_col;
    wire signed [319:0] pe_acc_raw;

    // 1. FSM Controller Instance
    systolic_control ctrl_inst (
        .clk            (clk),
        .reset          (reset),
        .start          (start),
        .feed_start     (feed_start),
        .pe_array_reset (pe_array_reset),
        .busy           (busy),
        .done           (done),
        .state_out      (state_out)
    );

    // 2. Matrix Input Feed & Skewing Unit Instance
    matrix_feed feed_inst (
        .clk          (clk),
        .reset        (reset),
        .feed_start   (feed_start),
        .matrix_a     (matrix_a),
        .matrix_b     (matrix_b),
        .a_skewed_row (a_skewed_row),
        .b_skewed_col (b_skewed_col),
        .busy         ()
    );

    // 3. 4x4 Systolic PE Array Grid Instance
    systolic_array_4x4 grid_inst (
        .clk        (clk),
        .reset      (pe_array_reset | reset), // PE grid resets on global reset OR load pulse
        .a_in_row   (a_skewed_row),
        .b_in_col   (b_skewed_col),
        .pe_acc_out (pe_acc_raw)
    );

    // 4. Output Register Capture: Latch result matrix C when computation finishes
    always @(posedge clk) begin
        if (reset) begin
            matrix_c_out <= 320'sd0;
        end else if (done) begin
            matrix_c_out <= pe_acc_raw;
        end
    end

endmodule
