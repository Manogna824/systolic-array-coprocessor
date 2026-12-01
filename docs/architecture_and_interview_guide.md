# Technical Documentation & Interview Guide: 4x4 Systolic Array Coprocessor

A complete technical breakdown of the **4x4 Systolic Array Coprocessor** implemented in Verilog for FPGA deployment on the **Zybo Z7-10 (Zynq-7010 SoC)**.

---

## 1. System Architecture Overview

The coprocessor computes 4x4 signed matrix multiplication $C = A \times B$ where operands $A_{i,k}$ and $B_{k,j}$ are 8-bit signed integers ($\text{int8}$) and output matrix elements $C_{i,j}$ are 20-bit signed accumulators ($\text{int20}$).

### Top-Level Block Diagram:
```text
  +---------------------------------------------------------------------------------------+
  |                                     fpga_top.v                                        |
  |                                                                                       |
  |  +------------+  32 bytes   +-------------------+  320 bits   +------------+         |
  |  |  uart_rx   | ----------> |   systolic_top    | ----------> |  uart_tx   | --------> TXD Pin (W16)
  |  +------------+             +-------------------+             +------------+         |
  |        ^                              |                                               |
  |        |                              v                                               |
  |  RXD Pin (V12)              +-------------------+                                     |
  |                             |  systolic_control | (FSM: IDLE -> LOAD -> COMP -> DONE)   |
  |                             +-------------------+                                     |
  |                                       |                                               |
  |                                       v                                               |
  |                             +-------------------+                                     |
  |                             |    matrix_feed    | (Shift Register Triangular Skewing) |
  |                             +-------------------+                                     |
  |                                       |                                               |
  |                                       v                                               |
  |                             +-------------------+                                     |
  |                             |systolic_array_4x4 | (16 2D Interconnected PEs)            |
  |                             +-------------------+                                     |
  +---------------------------------------------------------------------------------------+
```

---

## 2. Processing Element (PE) Architecture

Each Processing Element (`pe.v`) is a synchronous Multiply-Accumulate (MAC) cell with 1-cycle pipeline delay registers for horizontal and vertical operand propagation.

### Mathematical Formulation inside PE$(i,j)$:
$$\text{acc\_out}[t+1] = \text{acc\_out}[t] + \left( \$signed(a\_in[t]) \times \$signed(b\_in[t]) \right)$$
$$a\_out[t+1] = a\_in[t], \quad b\_out[t+1] = b\_in[t]$$

### Bit-Width Protection Calculation:
- **Input Operands**: 8-bit signed ($\text{Range: } -128 \text{ to } +127$).
- **Maximum Product**: $-128 \times -128 = +16,384$ (16-bit signed representation).
- **Dot-Product Accumulation ($N=4$ terms)**: Maximum accumulated sum $\approx 4 \times 16,384 = 65,536$.
- **20-bit Accumulator Capacity**: Supports signed values up to $\pm 524,287$, guaranteeing **zero arithmetic overflow** across any 4x4 matrix multiplication workload.

---

## 3. Wavefront Synchronization & Skewing Logic

To ensure that Matrix A element $A_{i,k}$ moving rightwards and Matrix B element $B_{k,j}$ moving downwards meet at $PE(i,j)$ at the exact same clock cycle $t$, inputs are staggered using triangular shift registers in `matrix_feed.v`:

### Skew Delay Equations:
$$\text{Delay}\left(\text{Row } i \text{ of Matrix A}\right) = i \text{ clock cycles}$$
$$\text{Delay}\left(\text{Column } j \text{ of Matrix B}\right) = j \text{ clock cycles}$$

### Skew Wavefront Timeline:
```text
Cycle (t):     0      1      2      3      4      5      6
-------------------------------------------------------------
Row 0 (A):   A00    A01    A02    A03      0      0      0
Row 1 (A):     0    A10    A11    A12    A13      0      0
Row 2 (A):     0      0    A20    A21    A22    A23      0
Row 3 (A):     0      0      0    A30    A31    A32    A33

Col 0 (B):   B00    B10    B20    B30      0      0      0
Col 1 (B):     0    B01    B11    B21    B31      0      0
Col 2 (B):     0      0    B02    B12    B22    B32      0
Col 3 (B):     0      0      0    B03    B13    B23    B33
```

---

## 4. Latency, Throughput & Hardware Performance

### Performance Metrics (for $N \times N = 4 \times 4$ Matrix Multiplication):
- **Matrix Dimension ($N$)**: $4$
- **Total MAC Operations**: $N^3 = 4^3 = 64 \text{ MAC operations}$
- **Computation Latency**: $3N - 2 = 3(4) - 2 = 10 \text{ clock cycles}$
  - At 125 MHz PL clock ($8 \text{ ns}$ period), computation completes in $10 \times 8 \text{ ns} = \mathbf{80 \text{ ns}}$!
- **Compute Throughput**:
  $$\text{Throughput} = \frac{64 \text{ MACs}}{10 \text{ cycles}} = 6.4 \text{ MACs / cycle} = 12.8 \text{ GOP/s (at 125 MHz)}$$
- **DSP Slices Used**: Exactly 16 DSP48E1 primitives on the Zynq-7010 PL.

---

## 5. Technical Interview Q&A Preparation

### Q1: Why did you choose 20-bit accumulators for 8-bit signed inputs?
> **Answer**: Multiplying two 8-bit signed numbers yields a 16-bit signed product. A 4x4 matrix dot product sums 4 of these 16-bit products. Since $\log_2(4) = 2$ bits, 18 bits are strictly required to prevent worst-case overflow. We chose 20 bits to provide extra headroom against overflow and align cleanly with 320-bit total output bus boundaries.

### Q2: What is the difference between Systolic Arrays vs SIMD/Vector Processors?
> **Answer**: In standard SIMD architectures, operands must be broadcast from a central memory/register file to all functional units every cycle, causing massive wire routing congestion and high power consumption. In a **Systolic Array**, data flows locally from neighbor to neighbor in a rhythmic "heartbeat" fashion. Memory bandwidth requirements are reduced by a factor of $N$ because data elements are reused $N$ times as they travel across the grid.

### Q3: How did Xilinx Vivado synthesize your PE module?
> **Answer**: Vivado automatically infers Xilinx **DSP48E1** hardware primitives for each `pe.v` instance. The 8-bit multiplier maps into the $25 \times 18$ multiplier block of the DSP48E1, and the 20-bit adder/accumulator maps into the 48-bit ALU accumulator, achieving optimal clock frequencies exceeding 300 MHz on 7-series FPGAs.

### Q4: How would you scale this design to an $8 \times 8$ or $32 \times 32$ array?
> **Answer**: Due to the fully parameterized structural design, scaling to $N \times N$ requires updating `N=8` in the `generate` loops of `systolic_array_4x4.v` and increasing the skew shift register stages in `matrix_feed.v` from $3$ to $N-1$. The total computation latency scales linearly as $3N - 2$ clock cycles.

### Q5: How do you verify hardware performance live using Vivado ILA (Integrated Logic Analyzer)?
> **Answer**: In Vivado, we can mark internal signals like `state_out`, `feed_start`, `a_skewed_row`, and `matrix_c_out` with `(* mark_debug = "true" *)` in Verilog, or instantiate the **ILA Core IP** (Integrated Logic Analyzer) in Vivado IP Integrator. This allows capturing real-time hardware signal waveforms directly from the Zybo Z7-10 board via the JTAG cable while the coprocessor executes.
