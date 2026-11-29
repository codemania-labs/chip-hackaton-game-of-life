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

`timescale 1ns / 1ps
`default_nettype none

module game_of_life_ctrl #(
    parameter bit BOUNDED_BOARD = 1'b0,  // 0 = wrap-around, 1 = dead borders
    parameter int N_CELLS       = 225,   // total cells to initialize
    parameter int ROWS          = 15,
    parameter int COLS          = 15
) (
    input  logic clk,            // System clock
    input  logic reset_n,        // Active-low hardware power-on reset
    input  logic stop,           // External stop: 1 = freeze game, 0 = run
    input  logic soft_reset,     // External board reset: makes and loads a new board

    // Outputs to the board (register_board)
    output logic fill_en,        // shift fill_bit into board1 this cycle
    output logic fill_bit,       // random or EPFL logo bit for board1
    output logic load_init,      // 1-cycle strobe: copy board1 into board0
    output logic running,        // 1 = game evolves, 0 = frozen (stop, filling, or logo mode)
    output logic bounded_board   // Static board boundary mode
);

    localparam int COUNT_BITS = $clog2(N_CELLS + 1);

    // 15x15 EPFL Wordmark Bitmap (Row 0 = top [224:210], Row 14 = bottom [14:0])
    localparam logic [224:0] EPFL_LOGO = {
        15'b000000000000000, // Row 0
        15'b000000000000000, // Row 1
        15'b000000000000000, // Row 2
        15'b011101110111010, // Row 3:  E   P   F   L
        15'b010001010100010, // Row 4:  E   P P F   L
        15'b011001110110010, // Row 5:  EE  PPP FF  L
        15'b010001000100010, // Row 6:  E   P   F   L
        15'b011101000100011, // Row 7:  EEE P   F   LL
        15'b000000000000000, // Row 8
        15'b011111111111110, // Row 9:  Underline bar
        15'b000000000000000, // Row 10
        15'b000000000000000, // Row 11
        15'b000000000000000, // Row 12
        15'b000000000000000, // Row 13
        15'b000000000000000  // Row 14
    };

    logic [30:0]           lfsr;
    logic [COUNT_BITS-1:0] fill_count;
    logic                  mode_reg;    // 1 FF: 0 = GoL (75%), 1 = EPFL Logo (25%)
    logic                  soft_reset_prev;
    logic                  soft_reset_rise;
    logic                  logo_bit;

    typedef enum logic [1:0] {
        S_FILL   = 2'd0,
        S_UPLOAD = 2'd1,
        S_READY  = 2'd2
    } state_t;

    state_t state;

    assign bounded_board = BOUNDED_BOARD;

    // Free-running 31-bit Fibonacci LFSR (x^31 + x^28 + 1)
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) lfsr <= 31'h5A3F_1E97;
        else          lfsr <= {lfsr[29:0], lfsr[30] ^ lfsr[27]};
    end

    // Edge-detect external soft_reset
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) soft_reset_prev <= 1'b0;
        else          soft_reset_prev <= soft_reset;
    end

    assign soft_reset_rise = soft_reset & ~soft_reset_prev;

    // Keep the original 15x15 pattern centered when the board size changes.
    localparam int LOGO_ROW = (ROWS > 15) ? (ROWS - 15) / 2 : 0;
    localparam int LOGO_COL = (COLS > 15) ? (COLS - 15) / 2 : 0;
    wire [COUNT_BITS-1:0] fill_index = COUNT_BITS'(N_CELLS) - fill_count;
    wire [COUNT_BITS-1:0] logo_row = fill_index / COLS;
    wire [COUNT_BITS-1:0] logo_col = fill_index % COLS;
    assign logo_bit = (fill_count != '0 && logo_row >= LOGO_ROW && logo_row < LOGO_ROW + 15 &&
                       logo_col >= LOGO_COL && logo_col < LOGO_COL + 15)
                      ? EPFL_LOGO[(logo_row - LOGO_ROW) * 15 + logo_col - LOGO_COL]
                      : 1'b0;

    assign fill_bit = mode_reg ? logo_bit : lfsr[30];

    // State Machine & Biased Mode Latch
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state      <= S_FILL;
            fill_count <= COUNT_BITS'(N_CELLS);
            mode_reg   <= 1'b0;
        end else if (soft_reset_rise) begin
            state      <= S_FILL;
            fill_count <= COUNT_BITS'(N_CELLS);
            mode_reg   <= lfsr[30] & lfsr[15]; // 25% probability of EPFL logo
        end else begin
            case (state)
                S_FILL: begin
                    fill_count <= fill_count - 1'b1;
                    if (fill_count == COUNT_BITS'(1)) state <= S_UPLOAD;
                end
                S_UPLOAD: state <= S_READY;
                default:  state <= S_READY;
            endcase
        end
    end

    // Combinational output decode
    always_comb begin
        fill_en   = (state == S_FILL);
        load_init = (state == S_UPLOAD);
        running   = ~stop && (state == S_READY) && !mode_reg;
    end

endmodule

`default_nettype wire
