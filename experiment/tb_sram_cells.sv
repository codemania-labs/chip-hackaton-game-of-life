`timescale 1ns/1ps
`default_nettype none

// Simplified functional stand-in, not an IHP timing or physical model.
module RM_IHPSG13_1P_256x8_c3_bm_bist (
    input wire A_CLK, A_MEN, A_WEN, A_REN, A_DLY,
    input wire [7:0] A_ADDR, A_DIN, A_BM,
    output reg [7:0] A_DOUT,
    input wire A_BIST_CLK, A_BIST_EN, A_BIST_MEN, A_BIST_WEN, A_BIST_REN,
    input wire [7:0] A_BIST_ADDR, A_BIST_DIN, A_BIST_BM
);
    reg [7:0] mem [0:255];
    integer b;
    always @(posedge A_CLK) begin
        if (A_MEN && A_WEN)
            for (b = 0; b < 8; b = b + 1)
                if (A_BM[b]) mem[A_ADDR][b] <= A_DIN[b];
        if (A_MEN && A_REN) A_DOUT <= mem[A_ADDR];
    end
endmodule

module tb_sram_cells;
    reg clk = 0, reset_n = 0, enable = 0;
    reg [7:0] address = 0;
    reg [2:0] write_mask = 0, write_data = 0;
    wire [2:0] read_data;
    wire read_valid;
    reg [2:0] expected [0:255];
    integer i;
    always #5 clk = ~clk;

    sram_cells dut (.*);

    task automatic write_cell(input [7:0] addr, input [2:0] mask, input [2:0] data);
        @(negedge clk); enable = 1; address = addr; write_mask = mask; write_data = data;
        @(posedge clk); #1;
        if (read_valid !== 0) $fatal(1, "write incorrectly marked valid");
    endtask

    task automatic read_cell(input [7:0] addr, input [2:0] value);
        @(negedge clk); enable = 1; address = addr; write_mask = 0;
        @(posedge clk); #1;
        if (!read_valid || read_data !== value)
            $fatal(1, "address %0d: got %b expected %b", addr, read_data, value);
    endtask

    initial begin
        repeat (2) @(negedge clk);
        reset_n = 1;
        for (i = 0; i < 256; i = i + 1) begin
            expected[i] = i % 8;
            write_cell(i, 3'b111, expected[i]);
        end
        for (i = 0; i < 256; i = i + 1) read_cell(i, expected[i]);
        for (i = 0; i < 256; i = i + 1) begin
            expected[i] = (expected[i] & 3'b101) | 3'b010;
            write_cell(i, 3'b010, 3'b010);
        end
        for (i = 0; i < 256; i = i + 1) read_cell(i, expected[i]);
        @(negedge clk); enable = 0;
        @(posedge clk); #1;
        if (read_valid !== 0) $fatal(1, "disabled read marked valid");
        @(negedge clk); reset_n = 0;
        #1; if (read_valid !== 0) $fatal(1, "reset failed");
        $display("PASS: 256 cells, masked writes, read validity");
        $finish;
    end
endmodule
`default_nettype wire
