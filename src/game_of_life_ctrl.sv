`timescale 1ns / 1ps
`default_nettype none

/*
Random start board for the game, loaded after power-on and after every reset button press.

Instead of holding a whole random board in its own N_CELLS-bit register, this module sends the
board one cell per clock cycle to the board memory (sram_board), row by row from the top left:
  S_FILL:   for N_CELLS clock cycles, fill_en = 1 sends one random bit (fill_bit)
  S_UPLOAD: load_init = 1 for one cycle: the board is complete (all cells ready or firing)
  S_READY:  the game runs / stops freely until the next soft_reset
A fill takes N_CELLS cycles (1,764 cycles = 70 us at 25 MHz for 42 x 42), far too short to see.
In logo mode (25% of the boards) the cells draw the 15 x 15 EPFL logo instead, scaled up by the
largest whole factor that fits (2x on 42 x 42) and centred.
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
    parameter int ROWS          = 42,    // board size
    parameter int COLS          = 42
) (
    input  logic clk,            // System clock
    input  logic reset_n,        // Active-low hardware power-on reset
    input  logic stop,           // External stop: 1 = freeze game, 0 = run
    input  logic soft_reset,     // External board reset: makes and loads a new board

    // Outputs to the board (sram_board)
    output logic fill_en,        // fill_bit is the next cell of the board
    output logic fill_bit,       // random or EPFL logo bit
    output logic load_init,      // 1-cycle strobe: the board is complete
    output logic running,        // 1 = game evolves, 0 = frozen (stop, filling, or logo mode)
    output logic bounded_board   // Static board boundary mode
);

    localparam int N_CELLS    = ROWS * COLS;
    localparam int COUNT_BITS = $clog2(N_CELLS + 1);
    localparam int ROW_BITS   = $clog2(ROWS);
    localparam int COL_BITS   = $clog2(COLS);
    // EPFL logo: LOGO_SCALE x LOGO_SCALE cells per logo pixel, centred on the board
    localparam int LOGO_SCALE = ((ROWS < COLS ? ROWS : COLS) / 15 > 0) ? (ROWS < COLS ? ROWS : COLS) / 15 : 1;
    localparam int LOGO_SIZE  = 15 * LOGO_SCALE;
    localparam int LOGO_ROW0  = (ROWS - LOGO_SIZE) / 2;
    localparam int LOGO_COL0  = (COLS - LOGO_SIZE) / 2;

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
    logic [ROW_BITS-1:0]   cell_row;    // cell that fill_bit goes to
    logic [COL_BITS-1:0]   cell_col;
    int                    logo_r, logo_c;  // its position in the logo bitmap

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

    // Logo pixel (row 0 = top = bits [224:210], column 0 = left = the MSB of each row) of the cell
    always_comb begin
        logo_r = (int'(cell_row) - LOGO_ROW0) / LOGO_SCALE;
        logo_c = (int'(cell_col) - LOGO_COL0) / LOGO_SCALE;
        if (int'(cell_row) >= LOGO_ROW0 && int'(cell_row) < LOGO_ROW0 + LOGO_SIZE &&
            int'(cell_col) >= LOGO_COL0 && int'(cell_col) < LOGO_COL0 + LOGO_SIZE)
            logo_bit = EPFL_LOGO[224 - (logo_r * 15 + logo_c)];
        else
            logo_bit = 1'b0;
    end

    // Cell counters, in the order sram_board stores the cells (row by row, left to right)
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            cell_row <= '0;
            cell_col <= '0;
        end else if (soft_reset_rise) begin
            cell_row <= '0;
            cell_col <= '0;
        end else if (fill_en) begin
            if (cell_col == COL_BITS'(COLS - 1)) begin
                cell_col <= '0;
                cell_row <= cell_row + 1'b1;
            end else begin
                cell_col <= cell_col + 1'b1;
            end
        end
    end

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
