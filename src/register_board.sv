/*
Board0 is het algemene board waar input naar schrijft, vga uit leest en logica naar schrijft en uit leest. Dit board 
is random acces voor zowel write als read. Board1 wordt door logica gebruikt als bufferboard en is een shift register. 
Er is een write_enable die hoog moet staan om te kunnen schrijven. Active_board- read en write bepalen in welk board geschreven
of gelezen wordt. Toggle read shift het register board1 naar links om de volgende cel te kunnen uitlezen (beginnend bij (0,0)). 
Als write_enable en copy hoog zijn dan wordt het register board1 naar rechts geshift en wordt data_in op de eerste plaats gezet
(beginnende met de laatste cel).
*/

/*
Origineel geschreven door Sander, licht aangepast door Sieben
Aanpassingen Sieben:
 - gezorgd dat je van één bord kunt lezen terwijl je op het andere schrijft
 - gezorgd dat je een ander aantal rijen en kolommen kan hebben
 - x en y hernoemd naar row en col
*/


`default_nettype none
`timescale 1ns/1ps
module register_board #(
    parameter int row_count = 8,  // aantal pirowels
    parameter int col_count = 8   // Werkt niet voor row_count of col_count = 1    
) (
    input logic clk,
    input logic reset_n,
    input logic data_in,
    input logic q1_in,  // dying bit (Brian's Brain), only stored in board0
    input logic [$clog2(row_count) - 1:0] read_address_row,
    input logic [$clog2(col_count) - 1:0] read_address_col,
    input logic [$clog2(row_count) - 1:0] write_address_row,
    input logic [$clog2(col_count) - 1:0] write_address_col,
    input logic active_board_read,
    input logic toggle_read,
    input logic active_board_write,
    input logic write_enable,
    input logic manual_reset,
    input logic load_init,  // 1-cycle strobe: copy init_grid into board0 (all cells ready or firing)
    input logic [row_count*col_count-1:0] init_grid,  // bit row*col_count + col = firing

    output logic data_out,
    output logic q1_out,  // board0_q1 at the read address (always board0, also while reading board1)
    output logic [7:0] neighbour_out
);

    localparam int row_bits = $clog2(row_count);
    localparam int col_bits = $clog2(col_count);
    localparam [col_bits-1:0] COL_COUNT = col_bits'(col_count-1);

    logic board0 [row_count - 1:0][col_count - 1:0]; // grid (q0: firing / alive)
    logic board0_q1 [row_count - 1:0][col_count - 1:0]; // grid (q1: dying). board1 doesn't need it:
                                                        // the decider only needs q1 of the cell itself
    logic [row_count*col_count-1:0] board1 ; // previous grid

    integer row;
    integer col;

    always_ff @(posedge clk or negedge reset_n) begin 
        if (!reset_n) begin
            for (row=0; row < row_count; row++) begin
                for (col=0; col < col_count; col++) begin 
                    board0[row][col] <= 1'b0;
                    board0_q1[row][col] <= 1'b0;
                    board1[row*col_count + col] <= 1'b0;
                end
            end
        end
        else if (manual_reset) begin    // reset_n en manual reset moeten apart, anders faalt de gds
            for (row=0; row < row_count; row++) begin
                for (col=0; col < col_count; col++) begin 
                    board0[row][col] <= 1'b0;
                    board0_q1[row][col] <= 1'b0;
                    board1[row*col_count + col] <= 1'b0;
                end
            end
        end
        else if (load_init) begin  // random start pattern from game_of_life_ctrl
            for (row=0; row < row_count; row++) begin
                for (col=0; col < col_count; col++) begin
                    board0[row][col] <= init_grid[row*col_count + col];
                    board0_q1[row][col] <= 1'b0;
                end
            end
        end
        else begin
            if (write_enable) begin
                if(active_board_write && ~toggle_read) begin
                    board1 <= {data_in, board1[row_count*col_count-1:1]};
                end
                else begin
                    board0[write_address_row][write_address_col] <= data_in;
                    board0_q1[write_address_row][write_address_col] <= q1_in;
                end
            end
            if (toggle_read && ~active_board_write) begin
                board1 <= {board1[0], board1[row_count*col_count-1:1]};
            end
        end
    end

    // combinatorisch lezen
    assign q1_out = board0_q1[read_address_row][read_address_col];

    always_comb begin
        if(~active_board_read) begin
            data_out = board0[read_address_row][read_address_col];
            neighbour_out = 0;
        end
        else begin
            data_out = board1[0];
            neighbour_out = {/*7*/board1[(row_count-1)*col_count-1], /*6*/board1[row_count*col_count-1], /*5*/board1[col_count-1],
                             /*4*/board1[col_count], /*3*/board1[col_count+1], /*2*/board1[1],
                             /*1*/board1[(row_count-1)*col_count + 1], /*0*/board1[(row_count-1)*col_count]};
            // Horizontal wrapping fix: vertical wrapping works automatically (board1 is a ring), but for cells
            // in the first/last column the left/right neighbours are in the previous/next row of the ring.
            // The bits are put back in their real positions (0=N 1=NE 2=E 3=SE 4=S 5=SW 6=W 7=NW), because
            // the ripple rule uses N, W and SE individually (Conway / Brian's Brain only count neighbours).
            if (read_address_col == '0) begin
                neighbour_out[5] = /*SW*/ board1[2*col_count-1];
                neighbour_out[6] = /*W */ board1[col_count-1];
                neighbour_out[7] = /*NW*/ board1[row_count*col_count-1];
            end
            if (read_address_col == col_bits'(col_count-1)) begin
                neighbour_out[1] = /*NE*/ board1[(row_count-2)*col_count + 1];
                neighbour_out[2] = /*E */ board1[(row_count-1)*col_count + 1];
                neighbour_out[3] = /*SE*/ board1[1];
            end
        end
    end

endmodule

`default_nettype wire
