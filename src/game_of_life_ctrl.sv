`timescale 1ns / 1ps
`default_nettype none

/*
Random start board for the game, loaded after power-on and after every reset button press.

Instead of holding a whole random board in its own N_CELLS-bit register, this module reuses the
board's shift register (board1 in register_board), which is idle between generations:
  S_FILL:   for N_CELLS clock cycles, fill_en = 1 shifts one random bit (fill_bit) into board1
  S_UPLOAD: load_init = 1 for one cycle copies board1 into board0 (all cells ready or firing)
  S_READY:  the game runs / stops freely until the next soft_reset
A fill takes N_CELLS cycles (225 cycles = 9 us at 25 MHz for 15 x 15), far too short to see.
The game is held (running = 0) while a board is being made.

The random bits come from a 31-bit Fibonacci LFSR with the maximal-length polynomial
x^31 + x^28 + 1 (period 2^31 - 1, checked to be primitive). It steps every clock cycle, also
while the game runs, so the board after a reset depends on exactly when the button was pressed:
every reset gives a different board. The board after power-on is always the same.
Compared with a 225-bit LFSR that jumps 225 steps at once, this saves about 17,000 um2 on IHP.
*/

module game_of_life_ctrl #(
    parameter bit BOUNDED_BOARD = 1'b0,  // 0 = wrap-around, 1 = dead borders
    parameter int N_CELLS       = 100    // board size: rows * cols cells
) (
    input  logic clk,            // System clock
    input  logic reset_n,        // Active-low hardware power-on reset
    input  logic stop,           // External stop: 1 = freeze game, 0 = run
    input  logic soft_reset,     // External board reset: makes and loads a new board

    // Outputs to the board (register_board)
    output logic fill_en,        // shift fill_bit into board1 this cycle
    output logic fill_bit,       // random bit for board1
    output logic load_init,      // 1-cycle strobe: copy board1 into board0
    output logic running,        // 1 = game evolves, 0 = frozen (during stop or while making a board)
    output logic bounded_board   // Static board boundary mode
);

    localparam int COUNT_BITS = $clog2(N_CELLS + 1);

    logic [30:0]           lfsr;
    logic [COUNT_BITS-1:0] fill_count;  // bits still to shift in
    logic                  soft_reset_prev;
    logic                  soft_reset_rise;

    typedef enum logic [1:0] {
        S_FILL   = 2'd0,  // Shift N_CELLS random bits into board1
        S_UPLOAD = 2'd1,  // Pulse load_init = 1 to copy board1 into board0
        S_READY  = 2'd2   // Game runs/stops freely until next soft_reset
    } state_t;

    state_t state;

    assign bounded_board = BOUNDED_BOARD;
    assign fill_bit      = lfsr[30];

    // Free-running LFSR (never all zeros: it starts from a non-zero seed)
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) lfsr <= 31'h5A3F_1E97;
        else          lfsr <= {lfsr[29:0], lfsr[30] ^ lfsr[27]};
    end

    // Edge-detect external soft_reset so holding it high doesn't repeatedly reload
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            soft_reset_prev <= 1'b0;
        else
            soft_reset_prev <= soft_reset;
    end

    assign soft_reset_rise = soft_reset & ~soft_reset_prev;

    // State Machine
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state      <= S_FILL;
            fill_count <= COUNT_BITS'(N_CELLS);
        end else if (soft_reset_rise) begin
            state      <= S_FILL;  // make a new board
            fill_count <= COUNT_BITS'(N_CELLS);
        end else begin
            case (state)
                S_FILL: begin
                    fill_count <= fill_count - 1'b1;
                    if (fill_count == COUNT_BITS'(1)) state <= S_UPLOAD;  // last bit shifts in now
                end
                S_UPLOAD: state <= S_READY;
                default:  state <= S_READY;  // S_READY: stay until soft_reset_rise
            endcase
        end
    end

    // Combinational output decode
    always_comb begin
        fill_en   = (state == S_FILL);
        load_init = (state == S_UPLOAD);
        // Freeze the game whenever external stop is active or while making / loading a board
        running   = ~stop && (state == S_READY);
    end

endmodule

`default_nettype wire
