`timescale 1ns/1ps
module tb_seed_preview;
  // Board size and VGA layout: ROWS x COLS square cells of CELL px, centred with bars left/right
  localparam int ROWS = 32, COLS = 16, NN = ROWS * COLS, CELL = 15, GX = (640 - COLS * CELL) / 2;
  logic clk = 0, rst_n = 0;
  logic [7:0] ui_in = 8'h00;
  wire [7:0] uo_out;
  wire [NN-1:0] firing, dying;
  logic [NN-1:0] first, paused_at, before_reset;
  integer checked_pixels = 0, checked_bar_pixels = 0;
  integer n_loads;

  tt_um_kul_conway #(.TESTING(1'b1)) dut (
    .clk(clk), .rst_n(rst_n), .ena(1'b1), .ui_in(ui_in), .uio_in(8'b0),
    .uo_out(uo_out), .uio_out(), .uio_oe()
  );
  always #5 clk = ~clk;
  // The board is in the SRAM (behavioural model): word row = q0 of that row, word 32 + row = q1
  for (genvar r=0; r<ROWS; r++)
    for (genvar c=0; c<COLS; c++) begin
      assign firing[COLS*r+c] = dut.u_project_datapath.u_sram_board.u_sram.i_SRAM_1P_behavioral.memory[r][c];
      assign dying[COLS*r+c] = dut.u_project_datapath.u_sram_board.u_sram.i_SRAM_1P_behavioral.memory[32+r][c];
    end

  wire [9:0] x = dut.u_project_datapath.u_vga.pix_x;
  wire [9:0] y = dut.u_project_datapath.u_vga.pix_y;
  // The SRAM read and the registered uo_out each add a clock cycle: at pixel x, uo_out shows pixel
  // x-2, so sample two pixels into each cell. The grid is only checked once a start pattern has been
  // written completely (the SRAM starts out unknown, and while it is filled the VGA misses reads).
  logic board_valid = 0;
  always @(posedge clk) begin
    if (dut.u_project_datapath.fill_en) board_valid <= 0;
    else if (dut.u_project_datapath.load_init) board_valid <= 1;
  end
  always @(negedge clk) if (rst_n && y < 480 && y % CELL == 0) begin
    if (board_valid && x >= GX && x < GX + COLS * CELL && (x - GX) % CELL == 2) begin
      if ({uo_out[6:4],uo_out[2:0]} !== {6{firing[COLS*(y/CELL)+(x-GX)/CELL]}})
        $fatal(1, "VGA pixel mismatch at %d,%d", x, y);
      checked_pixels = checked_pixels + 1;
    end
    if (((x >= 1 && x < GX) || (x > GX + COLS * CELL && x < 640)) && x % 16 == 5) begin
      if ({uo_out[6:4],uo_out[2:0]} !== 6'b0) $fatal(1, "side bar not black at %d,%d", x, y);
      checked_bar_pixels = checked_bar_pixels + 1;
    end
  end

  // Count the start patterns game_of_life_ctrl loads (it first sends NN random bits, row by row)
  integer loads = 0;
  always @(posedge clk) if (dut.u_project_datapath.load_init) loads = loads + 1;
  task await_load(input integer n);
    wait (loads >= n);
    repeat (2) @(negedge clk);
  endtask

  task press(input integer pin);
    ui_in[pin] = 1;
    repeat (32) @(negedge clk);
    ui_in[pin] = 0;
    repeat (32) @(negedge clk);
  endtask

  // game_of_life_ctrl loads the EPFL logo instead of a random board 25% of the time, and the game
  // stays frozen on the logo, so press reset again until a random board comes up.
  task skip_logo;
    integer n;
    while (dut.u_project_datapath.u_seed.mode_reg) begin
      n = loads + 1;
      press(3);
      await_load(n);
    end
  endtask

  // A freshly loaded board: random (not empty, not full, no X) and nobody dying yet.
  task check_seed(input string what);
    if (dying !== '0 || firing === '0 || firing === '1 || (^firing) === 1'bx)
      $fatal(1, "invalid random grid %s", what);
    if (dut.running) $fatal(1, "game running right after %s", what);
  endtask

  function automatic logic live(input integer row, col, input logic bounded);
    if (bounded && (row < 0 || row >= ROWS || col < 0 || col >= COLS))
      return 1'b0;
    return firing[COLS*((row+ROWS)%ROWS)+(col+COLS)%COLS];
  endfunction

  task check_iteration(input logic [1:0] rule, input logic bounded);
    logic [NN-1:0] expected_firing, expected_dying;
    integer n;
    for (int r=0; r<ROWS; r++)
      for (int c=0; c<COLS; c++) begin
        n = 0;
        for (int dr=-1; dr<=1; dr++)
          for (int dc=-1; dc<=1; dc++)
            if ((dr!=0 || dc!=0) && live(r+dr,c+dc,bounded)) n=n+1;
        case (rule)
          0: expected_firing[COLS*r+c] = !firing[COLS*r+c] && !dying[COLS*r+c] && n==2;
          1: expected_firing[COLS*r+c] = (firing[COLS*r+c] ^ live(r-1,c,bounded)) & (live(r,c-1,bounded) | ~live(r+1,c+1,bounded));
          2: expected_firing[COLS*r+c] = dying[COLS*r+c] ^ (r == 0 ? firing[COLS*r+c] : live(r-1,c,0)) ^
               (r == ROWS-1 ? firing[COLS*r+c] : live(r+1,c,0)) ^ (c == 0 ? firing[COLS*r+c] : live(r,c-1,0)) ^
               (c == COLS-1 ? firing[COLS*r+c] : live(r,c+1,0));
          3: expected_firing[COLS*r+c] = (live(r-1,c,bounded) ^ live(r+1,c,bounded)) |
               (live(r,c+1,bounded) ^ live(r,c-1,bounded));
        endcase
        expected_dying[COLS*r+c] = (rule == 0 || rule == 2) && firing[COLS*r+c];
      end
    @(posedge dut.next_iter_busy);
    @(negedge dut.next_iter_busy);
    @(negedge clk);
    if (firing !== expected_firing || dying !== expected_dying)
      $fatal(1, "generation mismatch for rule=%b, bounded=%b", rule, bounded);
  endtask

  initial begin
    repeat (4) @(negedge clk);
    rst_n = 1;
    await_load(1);  // game_of_life_ctrl writes NN random bits into the SRAM, then loads the board
    skip_logo();
    check_seed("power-on");
    first = firing;
    repeat (420000) @(negedge clk);
    if (firing !== first || dut.running) $fatal(1, "board changed before Start");
    press(5);
    if (!dut.running) $fatal(1, "Start did not launch the game");
    if (firing !== first) $fatal(1, "Start must not reseed the board");
    check_iteration(0,0);
    check_iteration(0,0);

    press(0);
    if (dut.running) $fatal(1, "Stop did not pause");
    paused_at = firing;
    repeat (420000) @(negedge clk);
    if (firing !== paused_at) $fatal(1, "board changed while paused");
    ui_in[6] = 1;
    press(7);
    press(5);
    if (!dut.running) $fatal(1, "Start did not resume the game");
    if (firing !== paused_at) $fatal(1, "resume must keep the paused board");
    check_iteration(1,1);
    press(7);
    check_iteration(1,0);

    before_reset = firing;
    n_loads = loads + 1;
    press(3);
    await_load(n_loads);
    skip_logo();
    check_seed("the reset button");
    if (firing === before_reset || firing === first) $fatal(1, "reset did not load a new board");
    paused_at = firing;
    repeat (420000) @(negedge clk);
    if (firing !== paused_at || dut.running) $fatal(1, "board changed after reset before Start");
    press(5);
    if (!dut.running) $fatal(1, "Start after reset did not launch the game");
    check_iteration(1,0);
    press(0);
    ui_in[4] = 1;
    ui_in[6] = 0;
    repeat (8) @(negedge clk);
    press(5);
    check_iteration(2,0);
    check_iteration(2,0);
    press(0);
    ui_in[6] = 1;
    repeat (8) @(negedge clk);
    press(5);
    check_iteration(3,0);
    press(7);
    check_iteration(3,1);
    if (checked_pixels < NN || checked_bar_pixels < 100) $fatal(1, "insufficient VGA samples");
    $display("PASS: random board on power-on and reset, Start/Stop, VGA and all four rules");
    $finish;
  end

  initial begin
    #150000000;
    $fatal(1, "test timed out");
  end
endmodule
