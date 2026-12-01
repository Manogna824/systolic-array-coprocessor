// ============================================================================
// Module Name: systolic_array_4x4
// Description: 4x4 Grid of Processing Elements (PEs) for Systolic Matrix
//              Multiplication.
// 
// Structural Dataflow Architecture:
// - Matrix A data flows horizontally (Left -> Right) across 4 rows.
// - Matrix B data flows vertically (Top -> Bottom) across 4 columns.
// - Boundary PEs (row 0 and column 0) receive inputs directly from 
//   a_in_row and b_in_col.
// - Internal PEs receive registered passthrough inputs from their 
//   left and top neighbors.
// - Exposes 16 x 20-bit accumulator outputs (320 bits total).
// ============================================================================

`timescale 1ns / 1ps

module systolic_array_4x4 (
    input  wire        clk,          // System clock
    input  wire        reset,        // Synchronous active-high reset
    
    // Boundary Inputs (4 rows x 8 bits = 32 bits, 4 cols x 8 bits = 32 bits)
    input  wire signed [31:0] a_in_row, // Matrix A row inputs [Row3, Row2, Row1, Row0]
    input  wire signed [31:0] b_in_col, // Matrix B col inputs [Col3, Col2, Col1, Col0]

    // Accumulator Outputs: 16 PEs x 20 bits = 320 bits
    // Flat indexing: PE(row r, col c) acc_out is at pe_acc_out[(r*4 + c)*20 +: 20]
    output wire signed [319:0] pe_acc_out
);

    // Internal interconnect matrices for horizontal (a) and vertical (b) passthrough
    wire signed [7:0] a_inter [0:3][0:3];
    wire signed [7:0] b_inter [0:3][0:3];

    // Genvar loop variables for structural 4x4 PE instantiation
    genvar r, c;

    generate
        for (r = 0; r < 4; r = r + 1) begin : ROW
            for (c = 0; c < 4; c = c + 1) begin : COL
                
                // Wire definitions for PE inputs
                wire signed [7:0] pe_a_in;
                wire signed [7:0] pe_b_in;
                wire signed [7:0] pe_a_out;
                wire signed [7:0] pe_b_out;

                // Boundary routing: Column 0 gets external a_in_row, others get a_inter from left neighbor
                assign pe_a_in = (c == 0) ? a_in_row[(r*8) +: 8] : a_inter[r][c-1];

                // Boundary routing: Row 0 gets external b_in_col, others get b_inter from top neighbor
                assign pe_b_in = (r == 0) ? b_in_col[(c*8) +: 8] : b_inter[r-1][c];

                // Instantiate Processing Element (PE)
                pe pe_inst (
                    .clk     (clk),
                    .reset   (reset),
                    .a_in    (pe_a_in),
                    .b_in    (pe_b_in),
                    .a_out   (pe_a_out),
                    .b_out   (pe_b_out),
                    .acc_out (pe_acc_out[(r*4 + c)*20 +: 20])
                );

                // Drive internal passthrough interconnects
                assign a_inter[r][c] = pe_a_out;
                assign b_inter[r][c] = pe_b_out;

            end
        end
    endgenerate

endmodule
