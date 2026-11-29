// The IHP SG13G2 SRAM macro RM_IHPSG13_1P_64x16_c2 (64 words x 16 bits, single port).
//
// Single port, synchronous: on a rising A_CLK with A_MEN = 1, A_WEN = 1 writes A_DIN to A_ADDR and
// A_REN = 1 reads A_ADDR to A_DOUT (A_DOUT holds its value until the next read). A_DLY must be 1.
//
// - synthesis (Yosys defines SYNTHESIS): a blackbox, the macro itself comes from macro/ (MACROS in
//   src/config.json; GDS, LEF and timing libraries copied from the IHP Open PDK, Apache-2.0)
// - Verilator based tools (the LibreLane linter, the VGA playground): the small behavioural model
//   below, so that the board shows up in the playground
// - simulation (SIM defined, or the test Makefile): the IHP behavioural model in test/sram_model/

`default_nettype none

`ifndef SIM
`ifdef SYNTHESIS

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

`else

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
  reg [15:0] memory [0:63];
  reg [15:0] dout;

  always @(posedge A_CLK) begin
    if (A_MEN && A_WEN) memory[A_ADDR] <= A_DIN;
    if (A_MEN && A_REN) dout <= memory[A_ADDR];
  end

  assign A_DOUT = dout;

  wire _unused_ok = A_DLY;  // timing only, no effect on the function
endmodule

`endif
`endif

`default_nettype wire
