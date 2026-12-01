# 4x4 Systolic Array Matrix Multiplication Coprocessor (Zybo Z7-10)

A Verilog implementation of a **4x4 Systolic Array Coprocessor** for signed `int8` matrix multiplication ($C = A \times B$ with 20-bit signed accumulators), targeting the **Digilent Zybo Z7-10 (XC7Z010CLG400-1)** FPGA with a PL-side UART interface (`115200` baud, 8N1).

## Architecture Overview

```text
  uart_rx (V12) ──► fpga_top ──► systolic_top ──► uart_tx (W16)
                       │              ├── systolic_control (FSM: IDLE -> LOADING -> COMPUTING -> DONE)
                       │              ├── matrix_feed      (Triangular skew shift registers)
                       │              └── systolic_array_4x4 (4x4 grid of DSP48E1 MAC PEs)
                       └── BTN0 (Reset), BTN1 (Self-Test), LED0..LED3 (Status)
```

- **Operands**: Two $4 \times 4$ matrices of 8-bit signed integers (`int8`, 16 bytes each).
- **Accumulators**: 16 $\times$ 20-bit signed accumulators (`320` bits / `40` bytes total), preventing overflow for 4-term `int8` dot products.
- **Dataflow**: Input matrices are staggered via triangular shift registers in `matrix_feed.v` (row $i$ of $A$ delayed by $i$ cycles, column $j$ of $B$ delayed by $j$ cycles) so wavefronts align across the $4 \times 4$ array (`systolic_array_4x4.v`).
- **UART Protocol (`fpga_top.v`)**:
  1. Send `32` bytes over UART RX (`16` bytes for Matrix A + `16` bytes for Matrix B, row-major).
  2. Coprocessor computes $C = A \times B$ in `10` clock cycles at `125 MHz`.
  3. Receive `40` bytes over UART TX (`16` $\times$ 20-bit signed values packed little-endian across 320 bits).
  4. Pressing `BTN1` (`P16`) triggers an on-chip self-test and lights `LED3` (`D18`) on completion.

## Repository Structure

| File | Description |
| :--- | :--- |
| `pe.v` | Processing Element: synchronous `int8` MAC with `use_dsp = "yes"` and 20-bit accumulator |
| `matrix_feed.v` | Triangular shift-register skewing logic for Matrix A rows and Matrix B columns |
| `systolic_array_4x4.v` | Structural $4 \times 4$ 2D grid of `pe` instances |
| `systolic_control.v` | FSM controller (`IDLE`, `LOADING`, `COMPUTING`, `DONE`) tracking the 10-cycle pipeline |
| `systolic_top.v` | Top-level coprocessor integrating controller, feed unit, array, and `matrix_c_out` register |
| `uart_rx.v`, `uart_tx.v` | 8N1 UART receiver and transmitter parameterized for `125 MHz` / `115200` baud |
| `fpga_top.v` | Zybo Z7-10 PL top-level wrapper with UART protocol FSM, `BTN1` self-test, LEDs, and `mark_debug` probes |
| `zybo_z7_10.xdc` | Pinout and 125 MHz clock constraints for Digilent Zybo Z7-10 (`K17`, PMOD JE `V12`/`W16`, `BTN0`/`BTN1`, `LED0`–`LED3`) |
| `tb_*.v` | Verilog testbenches for `pe`, `matrix_feed`, `systolic_array_4x4`, `systolic_control`, and `systolic_top` |
| `build_full_project.tcl` | Vivado Tcl script to create the project, run synthesis/implementation, and generate `fpga_top.bit` |
| `run_synth_impl.tcl` | Vivado Tcl script to run synthesis/implementation and export timing, utilization, and power reports |
| `test_coprocessor_uart.py` | Python host verification script (`pyserial`, `numpy`) |
| `test_coprocessor.ps1` | Windows PowerShell native serial port verification script |
| `docs/architecture_and_interview_guide.md` | Detailed architecture notes, timing breakdown, and technical Q&A |

## Usage

### 1. Build Bitstream in Vivado
Run from Vivado Tcl / batch mode targeting `xc7z010clg400-1`:
```bash
vivado -mode batch -source build_full_project.tcl
```
*(Note: update `proj_dir` / `src_dir` inside `build_full_project.tcl` if building from a different directory.)*

### 2. Hardware Verification over UART
Connect a USB-UART TTL adapter to PMOD JE (`V12` RXD, `W16` TXD) at `115200` baud:

- **Python**:
  ```bash
  pip install pyserial numpy
  python test_coprocessor_uart.py COM3
  ```
- **PowerShell (Windows)**:
  ```powershell
  .\test_coprocessor.ps1 -PortName COM14
  ```
