// ============================================================================
// Module Name: tb_systolic_top
// Description: Full-System Integration Testbench for 4x4 Systolic Coprocessor.
// 
// Functionality:
// 1. Loads 4x4 matrices A and B (signed 8-bit).
// 2. Triggers start signal and waits for done.
// 3. Computes reference expected matrix C in testbench using integer math.
// 4. Compares hardware matrix_c_out against reference result element-by-element.
// 5. Outputs formatted 4x4 result matrices and generates VCD waveform file.
// ============================================================================

`timescale 1ns / 1ps

module tb_systolic_top;

    // Clock and Reset Signals
    reg         clk;
    reg         reset;
    reg         start;

    // Packed Matrix Inputs (128 bits each)
    reg  signed [127:0] matrix_a;
    reg  signed [127:0] matrix_b;

    // Hardware Outputs
    wire        busy;
    wire        done;
    wire signed [319:0] matrix_c_out;

    // Testbench Reference Matrices
    reg signed [7:0]  test_A [0:3][0:3];
    reg signed [7:0]  test_B [0:3][0:3];
    reg signed [19:0] expected_C [0:3][0:3];

    // Instantiate Top-Level Coprocessor DUT
    systolic_top uut (
        .clk          (clk),
        .reset        (reset),
        .start        (start),
        .matrix_a     (matrix_a),
        .matrix_b     (matrix_b),
        .busy         (busy),
        .done         (done),
        .matrix_c_out (matrix_c_out)
    );

    // 100 MHz Clock Generation (10 ns period)
    always #5 clk = ~clk;

    // Helper function to extract element C[r][c] from 320-bit output bus
    function signed [19:0] get_hw_c(input integer r, input integer c);
        get_hw_c = matrix_c_out[(r*4 + c)*20 +: 20];
    endfunction

    // Variables for matrix computation and test control
    integer r, c, k, test_case, errors = 0;

    // Task to pack 2D test arrays into 128-bit Verilog buses
    task pack_matrices;
        begin
            for (r = 0; r < 4; r = r + 1) begin
                for (c = 0; c < 4; c = c + 1) begin
                    matrix_a[(r*4 + c)*8 +: 8] = test_A[r][c];
                    matrix_b[(r*4 + c)*8 +: 8] = test_B[r][c];
                end
            end
        end
    endtask

    // Task to compute Golden Reference Matrix C in testbench integer math
    task compute_expected_C;
        begin
            for (r = 0; r < 4; r = r + 1) begin
                for (c = 0; c < 4; c = c + 1) begin
                    expected_C[r][c] = 20'sd0;
                    for (k = 0; k < 4; k = k + 1) begin
                        expected_C[r][c] = expected_C[r][c] + ($signed(test_A[r][k]) * $signed(test_B[k][c]));
                    end
                end
            end
        end
    endtask

    // Task to print 4x4 matrices formatted nicely in console
    task print_matrix_comparison;
        begin
            $display("\n--- HARDWARE RESULT MATRIX C ---");
            for (r = 0; r < 4; r = r + 1) begin
                $display(" Row %0d: [%7d, %7d, %7d, %7d]", 
                         r, get_hw_c(r,0), get_hw_c(r,1), get_hw_c(r,2), get_hw_c(r,3));
            end

            $display("\n--- GOLDEN REFERENCE MATRIX C ---");
            for (r = 0; r < 4; r = r + 1) begin
                $display(" Row %0d: [%7d, %7d, %7d, %7d]", 
                         r, expected_C[r][0], expected_C[r][1], expected_C[r][2], expected_C[r][3]);
            end
        end
    endtask

    initial begin
        // Waveform Dump setup for GTKWave / Vivado XSim waveform inspection
        $dumpfile("tb_systolic_top.vcd");
        $dumpvars(0, tb_systolic_top);

        clk      = 0;
        reset    = 1;
        start    = 0;
        matrix_a = 128'sd0;
        matrix_b = 128'sd0;

        $display("=========================================================");
        $display(" PHASE 6: FULL-SYSTEM 4x4 SYSTOLIC COPROCESSOR VERIFICATION");
        $display("=========================================================");

        #20;
        @(negedge clk);
        reset = 0;

        // ====================================================================
        // TEST CASE 1: Matrix A x Identity Matrix B
        // ====================================================================
        $display("\n---------------------------------------------------------");
        $display(" RUNNING TEST CASE 1: Matrix A x Identity Matrix B");
        $display("---------------------------------------------------------");
        
        // Matrix A: sequential integers 1 to 16
        test_A[0][0]= 1; test_A[0][1]= 2; test_A[0][2]= 3; test_A[0][3]= 4;
        test_A[1][0]= 5; test_A[1][1]= 6; test_A[1][2]= 7; test_A[1][3]= 8;
        test_A[2][0]= 9; test_A[2][1]=10; test_A[2][2]=11; test_A[2][3]=12;
        test_A[3][0]=13; test_A[3][1]=14; test_A[3][2]=15; test_A[3][3]=16;

        // Matrix B: 4x4 Identity Matrix
        test_B[0][0]= 1; test_B[0][1]= 0; test_B[0][2]= 0; test_B[0][3]= 0;
        test_B[1][0]= 0; test_B[1][1]= 1; test_B[1][2]= 0; test_B[1][3]= 0;
        test_B[2][0]= 0; test_B[2][1]= 0; test_B[2][2]= 1; test_B[2][3]= 0;
        test_B[3][0]= 0; test_B[3][1]= 0; test_B[3][2]= 0; test_B[3][3]= 1;

        pack_matrices();
        compute_expected_C();

        // Trigger start pulse synchronously at falling clock edge
        @(negedge clk);
        start = 1;
        @(negedge clk);
        start = 0;

        // Wait for coprocessor done assertion
        wait(done == 1'b1);
        @(posedge clk); #1;

        print_matrix_comparison();

        // Compare Hardware C vs Expected Golden C
        for (r = 0; r < 4; r = r + 1) begin
            for (c = 0; c < 4; c = c + 1) begin
                if (get_hw_c(r,c) !== expected_C[r][c]) begin
                    $display("[FAIL] Test 1 Mismatch at C[%0d][%0d]! HW=%d, Expected=%d", 
                             r, c, get_hw_c(r,c), expected_C[r][c]);
                    errors = errors + 1;
                end
            end
        end
        if (errors == 0) $display("[PASS] Test Case 1 verified successfully with 0 errors!");

        // ====================================================================
        // TEST CASE 2: Mixed Signed Operands Matrix A x Matrix B
        // ====================================================================
        $display("\n---------------------------------------------------------");
        $display(" RUNNING TEST CASE 2: Mixed Signed Operands (A x B)");
        $display("---------------------------------------------------------");
        
        test_A[0][0]=  2; test_A[0][1]= -1; test_A[0][2]=  0; test_A[0][3]=  3;
        test_A[1][0]= -4; test_A[1][1]=  5; test_A[1][2]= -2; test_A[1][3]=  1;
        test_A[2][0]=  0; test_A[2][1]=  3; test_A[2][2]=  4; test_A[2][3]= -2;
        test_A[3][0]=  1; test_A[3][1]= -2; test_A[3][2]=  3; test_A[3][3]=  5;

        test_B[0][0]= -3; test_B[0][1]=  2; test_B[0][2]=  1; test_B[0][3]=  0;
        test_B[1][0]=  4; test_B[1][1]= -1; test_B[1][2]=  3; test_B[1][3]=  2;
        test_B[2][0]=  2; test_B[2][1]=  0; test_B[2][2]= -4; test_B[2][3]=  1;
        test_B[3][0]= -1; test_B[3][1]=  3; test_B[3][2]=  0; test_B[3][3]= -2;

        pack_matrices();
        compute_expected_C();

        @(negedge clk);
        start = 1;
        @(negedge clk);
        start = 0;

        wait(done == 1'b1);
        @(posedge clk); #1;

        print_matrix_comparison();

        for (r = 0; r < 4; r = r + 1) begin
            for (c = 0; c < 4; c = c + 1) begin
                if (get_hw_c(r,c) !== expected_C[r][c]) begin
                    $display("[FAIL] Test 2 Mismatch at C[%0d][%0d]! HW=%d, Expected=%d", 
                             r, c, get_hw_c(r,c), expected_C[r][c]);
                    errors = errors + 1;
                end
            end
        end
        if (errors == 0) $display("[PASS] Test Case 2 verified successfully with 0 errors!");

        // ====================================================================
        // FINAL SUMMARY REPORT
        // ====================================================================
        $display("\n=========================================================");
        if (errors == 0) begin
            $display(" SYSTEM VERIFICATION SUCCESS: ALL 4x4 COPROCESSOR TESTS PASSED!");
            $display(" [0 ERRORS ENCOUNTERED ACROSS ALL MATRIX TEST CASES]");
        end else begin
            $display(" SYSTEM VERIFICATION FAILED WITH %0d TOTAL ERRORS.", errors);
        end
        $display("=========================================================");

        $finish;
    end

endmodule
