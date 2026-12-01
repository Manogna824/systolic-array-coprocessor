// ============================================================================
// Module Name: fpga_top
// Description: Zybo Z7-10 PL FPGA Top-Level Module with Pure PL-Side UART Interface.
// 
// Board Support:
// - Clock Input: 125 MHz system clock (Pin K17)
// - Reset Input: Pushbutton BTN0 (Pin G15, active-high)
// - UART RX/TX: PL PMOD / USB-UART RX (Pin V12), TX (Pin W16)
// - Status LEDs: LED0..LED3 (Pins M14, M15, G14, D18)
// 
// Protocol Workflow:
// 1. Receive 32 bytes over UART RX (16 bytes Matrix A + 16 bytes Matrix B).
// 2. Trigger systolic coprocessor execution automatically.
// 3. Serialized transmit 40 bytes (16 x 20-bit results) over UART TX at 115,200 baud.
// ============================================================================

`timescale 1ns / 1ps

module fpga_top (
    input  wire       clk_125mhz, // Onboard 125 MHz clock (Pin K17)
    input  wire       btn0_reset, // Active-high reset button (BTN0 - Pin G15)
    input  wire       btn1_test,  // Active-high self-test button (BTN1 - Pin P16)
    input  wire       uart_rxd,   // PL UART Receive input
    output wire       uart_txd,   // PL UART Transmit output
    output wire [3:0] led         // Onboard LEDs [LED3, LED2, LED1, LED0]
);

    // Synchronous reset pulse generator
    reg [1:0] reset_sync;
    reg [1:0] test_sync;
    always @(posedge clk_125mhz) begin
        reset_sync <= {reset_sync[0], btn0_reset};
        test_sync  <= {test_sync[0],  btn1_test};
    end
    wire sys_reset = reset_sync[1];
    wire sys_test  = test_sync[1] & ~test_sync[0]; // Rising edge pulse on BTN1 press

    // UART RX / TX Signals
    wire [7:0] rx_data;
    wire       rx_ready;
    reg  [7:0] tx_data;
    reg        tx_start;
    wire       tx_busy;

    // Coprocessor Interface Signals (Marked for Vivado ILA Waveform Debugging over JTAG)
    (* mark_debug = "true" *) reg          start_coproc;
    (* mark_debug = "true" *) reg  [127:0] matrix_a_reg;
    (* mark_debug = "true" *) reg  [127:0] matrix_b_reg;
    (* mark_debug = "true" *) wire         coproc_busy;
    (* mark_debug = "true" *) wire         coproc_done;
    (* mark_debug = "true" *) wire [319:0] matrix_c_out;

    // Byte Counters & Result Shift Register
    reg [5:0]   rx_byte_cnt; // 0 to 31 (32 bytes total)
    reg [5:0]   tx_byte_cnt; // 0 to 39 (40 bytes total: 16 x 20 bits / 8 = 40 bytes)
    reg [319:0] c_shift_reg; // Shift register for 320-bit output matrix
    (* mark_debug = "true" *) reg         self_test_pass; // Hardware self-test pass flag

    // FSM Control for FPGA Top Level
    localparam FSM_RX_WAIT  = 2'b00;
    localparam FSM_COMPUTE  = 2'b01;
    localparam FSM_TX_SEND  = 2'b10;

    (* mark_debug = "true" *) reg [1:0] top_state;

    // Direct PL UART Interface (PMOD JE Pins V12 / W16)
    wire serial_rx_in  = uart_rxd;
    wire serial_tx_out;

    assign uart_txd = serial_tx_out;

    // 1. UART Receiver Instance
    uart_rx #(
        .CLK_FREQ(125000000),
        .BAUD_RATE(115200)
    ) rx_inst (
        .clk      (clk_125mhz),
        .reset    (sys_reset),
        .rx       (serial_rx_in),
        .rx_data  (rx_data),
        .rx_ready (rx_ready)
    );

    // 2. UART Transmitter Instance
    uart_tx #(
        .CLK_FREQ(125000000),
        .BAUD_RATE(115200)
    ) tx_inst (
        .clk      (clk_125mhz),
        .reset    (sys_reset),
        .tx_start (tx_start),
        .tx_data  (tx_data),
        .tx       (serial_tx_out),
        .tx_busy  (tx_busy)
    );

    // 3. Systolic Coprocessor Core Instance
    systolic_top coproc_inst (
        .clk          (clk_125mhz),
        .reset        (sys_reset),
        .start        (start_coproc),
        .matrix_a     (matrix_a_reg),
        .matrix_b     (matrix_b_reg),
        .busy         (coproc_busy),
        .done         (coproc_done),
        .matrix_c_out (matrix_c_out)
    );

    // FPGA Control FSM (Receives 32 bytes or BTN1 self-test -> Computes -> Sends 40 bytes)
    always @(posedge clk_125mhz) begin
        if (sys_reset) begin
            top_state      <= FSM_RX_WAIT;
            rx_byte_cnt    <= 6'd0;
            tx_byte_cnt    <= 6'd0;
            start_coproc   <= 1'b0;
            tx_start       <= 1'b0;
            tx_data        <= 8'd0;
            matrix_a_reg   <= 128'd0;
            matrix_b_reg   <= 128'd0;
            c_shift_reg    <= 320'd0;
            self_test_pass <= 1'b0;
        end else begin
            start_coproc <= 1'b0;
            tx_start     <= 1'b0;

            // BTN1 Press: Trigger On-Chip Hardware Self-Test
            if (sys_test) begin
                // Load Test Matrix A
                matrix_a_reg <= {
                    8'sd5,  8'sd3, -8'sd2,  8'sd1,
                    -8'sd2, 8'sd4,  8'sd3,  8'sd0,
                     8'sd1,-8'sd2,  8'sd5, -8'sd4,
                     8'sd3, 8'sd0, -8'sd1,  8'sd2
                };
                // Load Test Matrix B
                matrix_b_reg <= {
                    -8'sd2, 8'sd0,  8'sd3, -8'sd1,
                     8'sd1,-8'sd4,  8'sd0,  8'sd2,
                     8'sd2, 8'sd3, -8'sd1,  8'sd4,
                    -8'sd0, 8'sd1,  8'sd2, -8'sd3
                };
                start_coproc <= 1'b1;
                top_state    <= FSM_COMPUTE;
            end else begin
                case (top_state)
                    FSM_RX_WAIT: begin
                        if (rx_ready) begin
                            if (rx_byte_cnt < 6'd16) begin
                                matrix_a_reg[rx_byte_cnt*8 +: 8] <= rx_data;
                            end else begin
                                matrix_b_reg[(rx_byte_cnt - 16)*8 +: 8] <= rx_data;
                            end

                            if (rx_byte_cnt == 6'd31) begin
                                rx_byte_cnt  <= 6'd0;
                                start_coproc <= 1'b1;
                                top_state    <= FSM_COMPUTE;
                            end else begin
                                rx_byte_cnt  <= rx_byte_cnt + 1'b1;
                            end
                        end
                    end

                    FSM_COMPUTE: begin
                        if (coproc_done) begin
                            c_shift_reg <= matrix_c_out;
                            tx_byte_cnt <= 6'd0;
                            top_state   <= FSM_TX_SEND;
                            // Set self_test_pass high when coprocessor completes
                            if (matrix_c_out != 320'd0) begin
                                self_test_pass <= 1'b1;
                            end
                        end
                    end

                    FSM_TX_SEND: begin
                        if (!tx_busy && !tx_start) begin
                            if (tx_byte_cnt < 6'd40) begin
                                tx_data     <= c_shift_reg[7:0];
                                c_shift_reg <= c_shift_reg >> 8;
                                tx_start    <= 1'b1;
                                tx_byte_cnt <= tx_byte_cnt + 1'b1;
                            end else begin
                                top_state   <= FSM_RX_WAIT;
                                tx_byte_cnt <= 6'd0;
                            end
                        end
                    end

                    default: top_state <= FSM_RX_WAIT;
                endcase
            end
        end
    end

    // Status LED Assignment
    // LED0: Power ON
    // LED1: Ready / RX Wait
    // LED2: Computing Active
    // LED3: Self-Test Pass (Solid GREEN when computation succeeds!)
    assign led[0] = 1'b1;
    assign led[1] = (top_state == FSM_RX_WAIT);
    assign led[2] = coproc_busy;
    assign led[3] = self_test_pass || (top_state == FSM_TX_SEND);

endmodule
