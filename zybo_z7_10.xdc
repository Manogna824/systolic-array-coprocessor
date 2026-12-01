# ============================================================================
# Constraints File: zybo_z7_10.xdc
# Target Board: Digilent Zybo Z7-10 (Zynq-7010 SoC) - PL Side
# Module: fpga_top
# ============================================================================

## Clock Signal (125 MHz PL Oscillator on Pin K17)
set_property -dict { PACKAGE_PIN K17   IOSTANDARD LVCMOS33 } [get_ports { clk_125mhz }];
create_clock -add -name sys_clk_pin -period 8.00 -waveform {0 4} [get_ports { clk_125mhz }];

## Pushbuttons (BTN0 - Reset Pin G15, BTN1 - Self Test Pin P16)
set_property -dict { PACKAGE_PIN G15   IOSTANDARD LVCMOS33 } [get_ports { btn0_reset }];
set_property -dict { PACKAGE_PIN P16   IOSTANDARD LVCMOS33 } [get_ports { btn1_test  }];

## PL-Side UART Pins (PMOD Header JE - Pins V12 & W16)
## Connect to USB-UART TTL serial adapter (FTDI / CP2102): RXD -> V12, TXD -> W16
set_property -dict { PACKAGE_PIN V12   IOSTANDARD LVCMOS33 } [get_ports { uart_rxd }]; # PMOD JE1 (RX)
set_property -dict { PACKAGE_PIN W16   IOSTANDARD LVCMOS33 } [get_ports { uart_txd }]; # PMOD JE2 (TX)

## Onboard Status LEDs (LED0..LED3)
## LED0: Power/Ready, LED1: RX Active, LED2: Coprocessor Computing, LED3: TX Sending
set_property -dict { PACKAGE_PIN M14   IOSTANDARD LVCMOS33 } [get_ports { led[0] }]; # LED0
set_property -dict { PACKAGE_PIN M15   IOSTANDARD LVCMOS33 } [get_ports { led[1] }]; # LED1
set_property -dict { PACKAGE_PIN G14   IOSTANDARD LVCMOS33 } [get_ports { led[2] }]; # LED2
set_property -dict { PACKAGE_PIN D18   IOSTANDARD LVCMOS33 } [get_ports { led[3] }]; # LED3
