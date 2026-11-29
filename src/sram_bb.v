// The IHP SG13G2 SRAM macro RM_IHPSG13_1P_256x16_c2_bm_bist (256 words x 16 bits, single port).
//
// Single port, synchronous: on a rising A_CLK with A_MEN = 1, A_WEN = 1 writes A_DIN to A_ADDR (only
// the bits set in the bit mask A_BM) and A_REN = 1 reads A_ADDR to A_DOUT (A_DOUT holds its value
// until the next access). A_DLY must be 1. The A_BIST_* port is a second set of inputs for memory
// self test, used instead of the A_* inputs while A_BIST_EN = 1; sram_board ties it off.
//
// - synthesis (Yosys defines SYNTHESIS): a blackbox, the macro itself comes from macro/ (MACROS in
//   src/config.json; GDS, LEF and timing libraries copied from the IHP Open PDK, Apache-2.0)
// - Verilator based tools (the LibreLane linter, the VGA playground): the small behavioural model
//   below (without the BIST port), so that the board shows up in the playground
// - simulation (SIM defined, or the test Makefile): the IHP behavioural model in test/sram_model/

`default_nettype none

`ifndef SIM
`ifdef SYNTHESIS

(* blackbox *)
module RM_IHPSG13_1P_256x16_c2_bm_bist (
    input  wire        A_CLK,
    input  wire        A_MEN,
    input  wire        A_WEN,
    input  wire        A_REN,
    input  wire [7:0]  A_ADDR,
    input  wire [15:0] A_DIN,
    input  wire        A_DLY,
    output wire [15:0] A_DOUT,
    input  wire [15:0] A_BM,
    input  wire        A_BIST_CLK,
    input  wire        A_BIST_EN,
    input  wire        A_BIST_MEN,
    input  wire        A_BIST_WEN,
    input  wire        A_BIST_REN,
    input  wire [7:0]  A_BIST_ADDR,
    input  wire [15:0] A_BIST_DIN,
    input  wire [15:0] A_BIST_BM
);
endmodule

`else

module RM_IHPSG13_1P_256x16_c2_bm_bist (
    input  wire        A_CLK,
    input  wire        A_MEN,
    input  wire        A_WEN,
    input  wire        A_REN,
    input  wire [7:0]  A_ADDR,
    input  wire [15:0] A_DIN,
    input  wire        A_DLY,
    output wire [15:0] A_DOUT,
    input  wire [15:0] A_BM,
    input  wire        A_BIST_CLK,
    input  wire        A_BIST_EN,
    input  wire        A_BIST_MEN,
    input  wire        A_BIST_WEN,
    input  wire        A_BIST_REN,
    input  wire [7:0]  A_BIST_ADDR,
    input  wire [15:0] A_BIST_DIN,
    input  wire [15:0] A_BIST_BM
);
  reg [15:0] memory [0:255];
  reg [15:0] dout;
  wire [15:0] written = (memory[A_ADDR] & ~A_BM) | (A_DIN & A_BM);

  always @(posedge A_CLK) begin
    if (A_MEN && A_WEN) begin
      memory[A_ADDR] <= written;
      dout <= written;  // like the IHP model: a write also shows up on A_DOUT
    end else if (A_MEN && A_REN) begin
      dout <= memory[A_ADDR];
    end
  end

  assign A_DOUT = dout;

  // timing only (A_DLY) or not modelled (self test port)
  wire _unused_ok = &{1'b0, A_DLY, A_BIST_CLK, A_BIST_EN, A_BIST_MEN, A_BIST_WEN, A_BIST_REN,
                      A_BIST_ADDR, A_BIST_DIN, A_BIST_BM};
endmodule

`endif
`endif

`default_nettype wire
