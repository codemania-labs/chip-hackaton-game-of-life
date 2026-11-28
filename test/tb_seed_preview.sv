`timescale 1ns/1ps
module tb_seed_preview;
  logic clk = 0, rst_n = 0;
  logic [7:0] ui_in = 8'h10;
  wire [7:0] uo_out;
  wire [99:0] firing, dying;
  logic [99:0] first, paused_at, before_reset;
  integer checked_pixels = 0;

  tt_um_kul_conway dut (
    .clk(clk), .rst_n(rst_n), .ena(1'b1), .ui_in(ui_in), .uio_in(8'b0),
    .uo_out(uo_out), .uio_out(), .uio_oe()
  );
  always #5 clk = ~clk;
  for (genvar r=0; r<10; r++)
    for (genvar c=0; c<10; c++) begin
      assign firing[10*r+c] = dut.u_project_datapath.u_register_board.board0[r][c];
      assign dying[10*r+c] = dut.u_project_datapath.u_register_board.board0_q1[r][c];
    end

  wire [9:0] x = dut.u_project_datapath.u_vga.pix_x;
  wire [9:0] y = dut.u_project_datapath.u_vga.pix_y;
  always @(negedge clk) if (rst_n &&
                            x < 640 && y < 480 && x % 64 == 1 && y % 48 == 0) begin
    if ({uo_out[6:4],uo_out[2:0]} !== {6{firing[10*(y/48)+x/64]}})
      $fatal(1, "VGA pixel mismatch at %d,%d", x, y);
    checked_pixels = checked_pixels + 1;
  end

  task press(input integer pin);
    ui_in[pin] = 1;
    repeat (32) @(negedge clk);
    ui_in[pin] = 0;
    repeat (32) @(negedge clk);
  endtask

  // A freshly loaded board: random (not empty, not full, no X) and nobody dying yet.
  task check_seed(input string what);
    if (dying !== 100'b0 || firing === 100'b0 || firing === {100{1'b1}} || (^firing) === 1'bx)
      $fatal(1, "invalid random grid %s", what);
    if (dut.running) $fatal(1, "game running right after %s", what);
  endtask

  function automatic logic live(input integer row, col, input logic bounded);
    if (bounded && (row < 0 || row >= 10 || col < 0 || col >= 10))
      return 1'b0;
    return firing[10*((row+10)%10)+(col+10)%10];
  endfunction

  task check_iteration(input logic ripple, bounded);
    logic [99:0] expected_firing, expected_dying;
    integer n;
    for (int r=0; r<10; r++)
      for (int c=0; c<10; c++) begin
        n = 0;
        for (int dr=-1; dr<=1; dr++)
          for (int dc=-1; dc<=1; dc++)
            if ((dr!=0 || dc!=0) && live(r+dr,c+dc,bounded)) n=n+1;
        expected_firing[10*r+c] = ripple
          ? (firing[10*r+c] ^ live(r-1,c,bounded)) & (live(r,c-1,bounded) | ~live(r+1,c+1,bounded))
          : !firing[10*r+c] && !dying[10*r+c] && n==2;
        expected_dying[10*r+c] = !ripple && firing[10*r+c];
      end
    @(posedge dut.next_iter_busy);
    @(negedge dut.next_iter_busy);
    @(negedge clk);
    if (firing !== expected_firing || dying !== expected_dying)
      $fatal(1, "generation mismatch for Ripple=%b, bounded=%b", ripple, bounded);
  endtask

  initial begin
    repeat (4) @(negedge clk);
    rst_n = 1;
    repeat (4) @(negedge clk);
    check_seed("power-on");  // game_of_life_ctrl loads a board right after reset_n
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
    press(3);
    check_seed("the reset button");
    if (firing === before_reset || firing === first) $fatal(1, "reset did not load a new board");
    paused_at = firing;
    repeat (420000) @(negedge clk);
    if (firing !== paused_at || dut.running) $fatal(1, "board changed after reset before Start");
    press(5);
    if (!dut.running) $fatal(1, "Start after reset did not launch the game");
    check_iteration(1,0);
    if (checked_pixels < 100) $fatal(1, "insufficient VGA samples");
    $display("PASS: random board on power-on and reset, Start/Stop, VGA, Brain and Ripple");
    $finish;
  end

  initial begin
    #75000000;
    $fatal(1, "test timed out");
  end
endmodule
