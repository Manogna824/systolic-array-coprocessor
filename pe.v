// ============================================================================
// Module Name: pe
// Description: Processing Element (PE) for a 4x4 Systolic Array Matrix Multiplier.
// 
// Functionality:
// - Latches horizontal input 'a_in' to 'a_out' on every clock cycle.
// - Latches vertical input 'b_in' to 'b_out' on every clock cycle.
// - Performs signed Multiply-Accumulate (MAC): 
//   acc_out <= acc_out + (a_in * b_in)
// - Uses 20-bit signed accumulator to prevent overflow during 4x4 matrix ops.
//   (Max theoretical product = 127 * 127 = 16129; 4 terms sum <= 64516 < 2^19)
// ============================================================================

(* use_dsp = "yes" *)
module pe (
    input  wire        clk,      // System clock (rising edge active)
    input  wire        reset,    // Synchronous active-high reset
    input  wire signed [7:0]  a_in,   // 8-bit signed operand input (Matrix A row data)
    input  wire signed [7:0]  b_in,   // 8-bit signed operand input (Matrix B col data)
    output reg  signed [7:0]  a_out,  // 8-bit signed passthrough to right neighbor
    output reg  signed [7:0]  b_out,  // 8-bit signed passthrough to bottom neighbor
    output reg  signed [19:0] acc_out // 20-bit signed accumulated result output
);

    // Synchronous Multiply-Accumulate and Passthrough Registering
    always @(posedge clk) begin
        if (reset) begin
            // Reset accumulator and passthrough registers to 0
            a_out   <= 8'sd0;
            b_out   <= 8'sd0;
            acc_out <= 20'sd0;
        end else begin
            // Register inputs to passthrough outputs for neighbor PEs (1 cycle delay)
            a_out   <= a_in;
            b_out   <= b_in;

            // Perform signed MAC operation using current cycle inputs
            acc_out <= acc_out + ($signed(a_in) * $signed(b_in));
        end
    end

endmodule
