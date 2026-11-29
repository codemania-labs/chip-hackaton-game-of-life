`default_nettype none
`timescale 1ns/1ps

// Prototype only: one address per cell, three independently writable state bits.
// The memory contents are undefined at power-on and must be initialized by the caller.
module sram_cells (
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enable,
    input  wire  [7:0] address,
    input  wire  [2:0] write_mask,
    input  wire  [2:0] write_data,
    output logic [2:0] read_data,
    output logic       read_valid
);
    wire writing = |write_mask;
    wire [7:0] dout;

    // A read is requested when write_mask is zero. A write preserves unmasked bits.
    RM_IHPSG13_1P_256x8_c3_bm_bist u_sram (
        .A_CLK(clk), .A_MEN(enable && reset_n),
        .A_WEN(writing), .A_REN(!writing), .A_ADDR(address),
        .A_DIN({5'b0, write_data}), .A_DLY(1'b1), .A_DOUT(dout),
        .A_BM({5'b0, write_mask}),
        .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0),
        .A_BIST_WEN(1'b0), .A_BIST_REN(1'b0), .A_BIST_ADDR(8'b0),
        .A_BIST_DIN(8'b0), .A_BIST_BM(8'b0)
    );

    assign read_data = dout[2:0];
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) read_valid <= 1'b0;
        else read_valid <= enable && !writing;
    end
endmodule

`default_nettype wire
