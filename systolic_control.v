// ============================================================================
// Module Name: systolic_control
// Description: FSM Control Logic for 4x4 Systolic Array Coprocessor.
// 
// FSM State Machine:
// - IDLE      (2'b00): Coprocessor ready. Waits for 'start' pulse.
// - LOADING   (2'b01): Asserts pe_array_reset to clear PE accumulators.
// - COMPUTING (2'b10): Triggers matrix_feed and tracks 10-cycle execution pipeline.
// - DONE      (2'b11): Asserts 'done' signal once PE(3,3) finishes final MAC.
// ============================================================================

`timescale 1ns / 1ps

module systolic_control (
    input  wire       clk,            // System clock
    input  wire       reset,          // Synchronous active-high reset
    input  wire       start,          // Start pulse from host/user
    
    output reg        feed_start,     // Pulse to matrix_feed to start streaming
    output reg        pe_array_reset, // Reset pulse to clear 16 PE accumulators
    output reg        busy,           // Coprocessor busy status signal
    output reg        done,           // Asserted when computation completes
    output wire [1:0] state_out       // FSM state for debugging/waveform tracing
);

    // FSM State Encodings
    localparam STATE_IDLE      = 2'b00;
    localparam STATE_LOADING   = 2'b01;
    localparam STATE_COMPUTING = 2'b10;
    localparam STATE_DONE      = 2'b11;

    reg [1:0] current_state, next_state;

    // Computation Cycle Counter (Needs 10 cycles total: 0..9)
    reg [3:0] comp_counter;

    assign state_out = current_state;

    // FSM Sequential State Register & Counter Logic
    always @(posedge clk) begin
        if (reset) begin
            current_state <= STATE_IDLE;
            comp_counter  <= 4'd0;
        end else begin
            current_state <= next_state;
            
            if (current_state == STATE_COMPUTING) begin
                comp_counter <= comp_counter + 1'b1;
            end else begin
                comp_counter <= 4'd0;
            end
        end
    end

    // FSM Next-State and Output Combinational Logic
    always @(*) begin
        // Default Outputs
        next_state     = current_state;
        feed_start     = 1'b0;
        pe_array_reset = 1'b0;
        busy           = 1'b1;
        done           = 1'b0;

        case (current_state)
            STATE_IDLE: begin
                busy = 1'b0;
                if (start) begin
                    next_state = STATE_LOADING;
                end
            end

            STATE_LOADING: begin
                pe_array_reset = 1'b1; // Clear PE accumulators for 1 cycle
                feed_start     = 1'b1; // Trigger matrix feed skewing
                next_state     = STATE_COMPUTING;
            end

            STATE_COMPUTING: begin
                // Computation takes 10 clock cycles (0 to 9) to propagate through grid
                if (comp_counter == 4'd9) begin
                    next_state = STATE_DONE;
                end
            end

            STATE_DONE: begin
                busy = 1'b0;
                done = 1'b1;
                if (start) begin
                    next_state = STATE_LOADING; // Allow immediate re-trigger
                end
            end

            default: next_state = STATE_IDLE;
        endcase
    end

endmodule
