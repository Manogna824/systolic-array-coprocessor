// ============================================================================
// Module Name: uart_tx
// Description: 8-N-1 UART Transmitter for 125 MHz System Clock (Zybo Z7-10).
// Baud Rate: 115,200 baud (Bit period = 125,000,000 / 115,200 = 1085 clock cycles)
// ============================================================================

`timescale 1ns / 1ps

module uart_tx #(
    parameter CLK_FREQ  = 125000000, // 125 MHz Zybo Z7-10 PL clock
    parameter BAUD_RATE = 115200     // Standard baud rate
)(
    input  wire       clk,
    input  wire       reset,
    input  wire       tx_start,     // Pulse high for 1 cycle to transmit byte
    input  wire [7:0] tx_data,      // 8-bit data byte to transmit
    output reg        tx,           // Serial TX line output
    output reg        tx_busy       // High while transmission is in progress
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE; // 1085 cycles

    localparam STATE_IDLE  = 2'b00;
    localparam STATE_START = 2'b01;
    localparam STATE_DATA  = 2'b10;
    localparam STATE_STOP  = 2'b11;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  tx_shift;

    always @(posedge clk) begin
        if (reset) begin
            state    <= STATE_IDLE;
            clk_cnt  <= 16'd0;
            bit_idx  <= 3'd0;
            tx       <= 1'b1; // Idle line is HIGH
            tx_busy  <= 1'b0;
            tx_shift <= 8'd0;
        end else begin
            case (state)
                STATE_IDLE: begin
                    tx      <= 1'b1;
                    tx_busy <= 1'b0;
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    
                    if (tx_start) begin
                        tx_shift <= tx_data;
                        tx_busy  <= 1'b1;
                        state    <= STATE_START;
                    end
                end

                STATE_START: begin
                    tx <= 1'b0; // Start bit is LOW
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        state   <= STATE_DATA;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                STATE_DATA: begin
                    tx <= tx_shift[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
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
                    tx <= 1'b1; // Stop bit is HIGH
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        state   <= STATE_IDLE;
                        tx_busy <= 1'b0;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                default: state <= STATE_IDLE;
            endcase
        end
    end

endmodule
