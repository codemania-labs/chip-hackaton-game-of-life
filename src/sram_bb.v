// Blackbox of the IHP SG13G2 SRAM macro RM_IHPSG13_1P_64x16_c2 (64 words x 16 bits, single port),
// for synthesis and linting. The layout, LEF and timing libraries are in macro/ (MACROS in
// src/config.json), the behavioural model for simulation is in test/sram_model/ (both copied from
// the IHP Open PDK, Apache-2.0). Simulation uses that model instead, so this file is skipped when
// SIM is defined (as in Tiny Tapeout's ttihp-cmos5l-sram-example).
//
// Single port, synchronous: on a rising A_CLK with A_MEN = 1, A_WEN = 1 writes A_DIN to A_ADDR and
// A_REN = 1 reads A_ADDR to A_DOUT (A_DOUT holds its value until the next read). A_DLY must be 1.

`default_nettype none

`ifndef SIM
/* verilator lint_off UNDRIVEN */
/* verilator lint_off UNUSEDSIGNAL */
(* blackbox *)
module RM_IHPSG13_1P_64x16_c2 (
    input  wire        A_CLK,
    input  wire        A_MEN,
    input  wire        A_WEN,
    input  wire        A_REN,
    input  wire [5:0]  A_ADDR,
    input  wire [15:0] A_DIN,
    input  wire        A_DLY,
    output wire [15:0] A_DOUT
);
endmodule
/* verilator lint_on UNUSEDSIGNAL */
/* verilator lint_on UNDRIVEN */
`endif

`default_nettype wire
