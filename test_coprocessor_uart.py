#!/usr/bin/env python3
"""
Hardware Test Script: Zybo Z7-10 4x4 Systolic Coprocessor UART Interface
Baud Rate: 115200 8N1
Requires: pip install pyserial numpy
"""

import sys
import time
import struct

try:
    import serial
    import numpy as np
except ImportError:
    print("Please install required packages: pip install pyserial numpy")
    sys.exit(1)

def test_systolic_fpga(port_name, baud_rate=115200):
    print(f"Connecting to Zybo Z7-10 Systolic Array Coprocessor on {port_name} at {baud_rate} baud...")
    ser = serial.Serial(port_name, baudrate=baud_rate, timeout=3.0)
    time.sleep(0.5)

    # 1. Define 4x4 Test Matrices
    matrix_a = np.array([
        [ 2, -1,  0,  3],
        [-4,  5, -2,  1],
        [ 0,  3,  4, -2],
        [ 1, -2,  3,  5]
    ], dtype=np.int8)

    matrix_b = np.array([
        [-3,  2,  1,  0],
        [ 4, -1,  3,  2],
        [ 2,  0, -4,  1],
        [-1,  3,  0, -2]
    ], dtype=np.int8)

    # Golden Reference Matrix C calculation
    expected_c = np.matmul(matrix_a.astype(np.int32), matrix_b.astype(np.int32))

    print("\nMatrix A (4x4 8-bit signed):")
    print(matrix_a)
    print("\nMatrix B (4x4 8-bit signed):")
    print(matrix_b)

    # 2. Pack Matrices into 32 bytes (16 bytes A + 16 bytes B)
    tx_bytes = bytearray()
    # Row-major packing for Matrix A
    for r in range(4):
        for c in range(4):
            tx_bytes.append(int(matrix_a[r, c]) & 0xFF)
    # Row-major packing for Matrix B
    for r in range(4):
        for c in range(4):
            tx_bytes.append(int(matrix_b[r, c]) & 0xFF)

    # 3. Transmit 32 bytes to FPGA over UART
    print(f"\nSending 32 bytes to FPGA over UART...")
    ser.write(tx_bytes)

    # 4. Receive 40 bytes response from FPGA (16 x 20-bit accumulators = 320 bits = 40 bytes)
    print("Waiting for 40 bytes hardware result matrix from FPGA...")
    rx_bytes = ser.read(40)

    if len(rx_bytes) < 40:
        print(f"Error: Timed out waiting for response! Received {len(rx_bytes)}/40 bytes.")
        ser.close()
        return

    # 5. Unpack 40 bytes (320 bits) into 16 x 20-bit signed integers
    hw_matrix_c = np.zeros((4, 4), dtype=np.int32)
    
    # 320-bit array from 40 bytes
    bit_array = []
    for b in rx_bytes:
        for bit_pos in range(8):
            bit_array.append((b >> bit_pos) & 1)

    for r in range(4):
        for c in range(4):
            idx = r * 4 + c
            # Reconstruct 20-bit integer
            val_20 = 0
            for b_i in range(20):
                val_20 |= (bit_array[idx*20 + b_i] << b_i)
            
            # Sign extension for 20-bit signed integer
            if val_20 & (1 << 19):
                val_20 -= (1 << 20)
            
            hw_matrix_c[r, c] = val_20

    print("\n--- HARDWARE RESULT MATRIX C (From Zybo Z7-10) ---")
    print(hw_matrix_c)

    print("\n--- EXPECTED GOLDEN MATRIX C ---")
    print(expected_c)

    if np.array_equal(hw_matrix_c, expected_c):
        print("\nSUCCESS: Hardware output matches Golden Reference Matrix C 100%!")
    else:
        print("\nMISMATCH: Hardware output differs from reference!")
    
    ser.close()

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python test_coprocessor_uart.py <COM_PORT>")
        print("Example: python test_coprocessor_uart.py COM3   (Windows) or /dev/ttyUSB1 (Linux)")
    else:
        test_systolic_fpga(sys.argv[1])
