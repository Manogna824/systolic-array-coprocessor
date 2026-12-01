// ============================================================================
// Module Name: matrix_feed
// Description: Input Feed and Skewing Logic for 4x4 Systolic Array.
// 
// Functionality:
// - Stores 4x4 Matrix A (row-major) and 4x4 Matrix B (col-major).
// - Generates unskewed element streams:
//     Unskewed Row i of A at step k: A[i][k]
//     Unskewed Col j of B at step k: B[k][j]
// - Applies triangular skew delay shift registers:
//     Row 0 / Col 0: 0 cycles delay
//     Row 1 / Col 1: 1 cycle delay  (1 register stage)
//     Row 2 / Col 2: 2 cycles delay (2 register stages)
//     Row 3 / Col 3: 3 cycles delay (3 register stages)
// 
// Skew Timing Diagram:
// Cycle (t):     0      1      2      3      4      5      6
// -------------------------------------------------------------
// Row 0 (A):   A00    A01    A02    A03      0      0      0
// Row 1 (A):     0    A10    A11    A12    A13      0      0
// Row 2 (A):     0      0    A20    A21    A22    A23      0
// Row 3 (A):     0      0      0    A30    A31    A32    A33
// 
// Col 0 (B):   B00    B10    B20    B30      0      0      0
// Col 1 (B):     0    B01    B11    B21    B31      0      0
// Col 2 (B):     0      0    B02    B12    B22    B32      0
// Col 3 (B):     0      0      0    B03    B13    B23    B33
// ============================================================================

`timescale 1ns / 1ps

module matrix_feed (
    input  wire        clk,            // System clock
    input  wire        reset,          // Synchronous active-high reset
    input  wire        feed_start,     // Trigger pulse to begin matrix feed streaming
    
    // Matrix Inputs (16 elements x 8 bits = 128 bits each)
    input  wire signed [127:0] matrix_a, // Packed 4x4 Matrix A (row-major)
    input  wire signed [127:0] matrix_b, // Packed 4x4 Matrix B (row-major)

    // Skewed Outputs to Boundary PEs
    output wire signed [31:0]  a_skewed_row, // 4 skewed row inputs to PE Col 0
    output wire signed [31:0]  b_skewed_col, // 4 skewed col inputs to PE Row 0
    output reg                 busy          // High during feed streaming
);

    // Internal Step Counter (0 to 9 cycles total feed window)
    reg [3:0] step_cnt;

    // Shift Registers for Row Skewing (Matrix A)
    reg signed [7:0] a_r1_d1;
    reg signed [7:0] a_r2_d1, a_r2_d2;
    reg signed [7:0] a_r3_d1, a_r3_d2, a_r3_d3;

    // Shift Registers for Column Skewing (Matrix B)
    reg signed [7:0] b_c1_d1;
    reg signed [7:0] b_c2_d1, b_c2_d2;
    reg signed [7:0] b_c3_d1, b_c3_d2, b_c3_d3;

    // Unskewed operand extraction based on current step_cnt
    reg signed [7:0] unskewed_a [0:3];
    reg signed [7:0] unskewed_b [0:3];

    integer i;

    // Combinational logic to select unskewed operands for current step k
    always @(*) begin
        for (i = 0; i < 4; i = i + 1) begin
            if (busy && step_cnt < 4) begin
                // Extract Row i, Column step_cnt of Matrix A
                unskewed_a[i] = matrix_a[(i*4 + step_cnt)*8 +: 8];
                // Extract Row step_cnt, Column i of Matrix B
                unskewed_b[i] = matrix_b[(step_cnt*4 + i)*8 +: 8];
            end else begin
                // Zero-padding when not active or after all 4 elements are sent
                unskewed_a[i] = 8'sd0;
                unskewed_b[i] = 8'sd0;
            end
        end
    end

    // Sequential Shift Register Logic
    always @(posedge clk) begin
        if (reset) begin
            step_cnt  <= 4'd0;
            busy      <= 1'b0;

            // Reset Row A skew registers
            a_r1_d1   <= 8'sd0;
            a_r2_d1   <= 8'sd0; a_r2_d2 <= 8'sd0;
            a_r3_d1   <= 8'sd0; a_r3_d2 <= 8'sd0; a_r3_d3 <= 8'sd0;

            // Reset Col B skew registers
            b_c1_d1   <= 8'sd0;
            b_c2_d1   <= 8'sd0; b_c2_d2 <= 8'sd0;
            b_c3_d1   <= 8'sd0; b_c3_d2 <= 8'sd0; b_c3_d3 <= 8'sd0;
        end else begin
            if (feed_start && !busy) begin
                busy     <= 1'b1;
                step_cnt <= 4'd0;
            end else if (busy) begin
                if (step_cnt == 4'd9) begin
                    busy     <= 1'b0;
                    step_cnt <= 4'd0;
                end else begin
                    step_cnt <= step_cnt + 1'b1;
                end
            end

            // --- Matrix A Row Skew Registers ---
            // Row 1: 1 stage delay
            a_r1_d1 <= unskewed_a[1];

            // Row 2: 2 stage delay
            a_r2_d1 <= unskewed_a[2];
            a_r2_d2 <= a_r2_d1;

            // Row 3: 3 stage delay
            a_r3_d1 <= unskewed_a[3];
            a_r3_d2 <= a_r3_d1;
            a_r3_d3 <= a_r3_d2;

            // --- Matrix B Col Skew Registers ---
            // Col 1: 1 stage delay
            b_c1_d1 <= unskewed_b[1];

            // Col 2: 2 stage delay
            b_c2_d1 <= unskewed_b[2];
            b_c2_d2 <= b_c2_d1;

            // Col 3: 3 stage delay
            b_c3_d1 <= unskewed_b[3];
            b_c3_d2 <= b_c3_d1;
            b_c3_d3 <= b_c3_d2;
        end
    end

    // Assign Skewed Outputs to Boundary Outputs
    // Row 0 / Col 0: Direct unskewed feed (0 cycles delay)
    assign a_skewed_row[7:0]   = unskewed_a[0];
    assign a_skewed_row[15:8]  = a_r1_d1;
    assign a_skewed_row[23:16] = a_r2_d2;
    assign a_skewed_row[31:24] = a_r3_d3;

    assign b_skewed_col[7:0]   = unskewed_b[0];
    assign b_skewed_col[15:8]  = b_c1_d1;
    assign b_skewed_col[23:16] = b_c2_d2;
    assign b_skewed_col[31:24] = b_c3_d3;

endmodule
