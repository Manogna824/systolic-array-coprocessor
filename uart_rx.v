// ============================================================================
// Module Name: uart_rx
// Description: 8-N-1 UART Receiver for 125 MHz System Clock (Zybo Z7-10).
// Baud Rate: 115,200 baud (Bit period = 125,000,000 / 115,200 = 1085 clock cycles)
// ============================================================================

`timescale 1ns / 1ps

module uart_rx #(
    parameter CLK_FREQ  = 125000000, // 125 MHz Zybo Z7-10 PL clock
    parameter BAUD_RATE = 115200     // Standard baud rate
)(
    input  wire       clk,
    input  wire       reset,
    input  wire       rx,           // Serial RX input line
    output reg  [7:0] rx_data,      // 8-bit received byte output
    output reg        rx_ready      // Active-high 1-cycle pulse when byte received
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE; // 1085 cycles
    localparam HALF_BIT     = CLKS_PER_BIT / 2;

    localparam STATE_IDLE  = 2'b00;
    localparam STATE_START = 2'b01;
    localparam STATE_DATA  = 2'b10;
    localparam STATE_STOP  = 2'b11;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  rx_shift;

    // Double-flop synchronizer to prevent metastability on rx input
    reg rx_sync_1, rx_sync_2;
    always @(posedge clk) begin
        rx_sync_1 <= rx;
        rx_sync_2 <= rx_sync_1;
    end

    always @(posedge clk) begin
        if (reset) begin
            state    <= STATE_IDLE;
            clk_cnt  <= 16'd0;
            bit_idx  <= 3'd0;
            rx_data  <= 8'd0;
            rx_ready <= 1'b0;
            rx_shift <= 8'd0;
        end else begin
            rx_ready <= 1'b0;

            case (state)
                STATE_IDLE: begin
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    if (rx_sync_2 == 1'b0) begin // Start bit detected (falling edge)
                        state <= STATE_START;
                    end
                end

                STATE_START: begin
                    if (clk_cnt == HALF_BIT) begin
                        if (rx_sync_2 == 1'b0) begin
                            clk_cnt <= 16'd0;
                            state   <= STATE_DATA;
                        end else begin
                            state   <= STATE_IDLE;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                STATE_DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        rx_shift[bit_idx] <= rx_sync_2;
                        
                        if (bit_idx == 3'd7) begin
                            state <= STATE_STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                STATE_STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        state    <= STATE_IDLE;
                        rx_data  <= rx_shift;
                        rx_ready <= 1'b1;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                default: state <= STATE_IDLE;
            endcase
        end
    end

endmodule
