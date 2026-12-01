// ASIC synthesis uses the hard macro. SIM uses the separate foundry model.
`default_nettype none

`ifndef SIM
`ifdef GF180_ASIC
(* blackbox *)
`endif
module gf180mcu_fd_ip_sram__sram256x8m8wm1 (
    input wire CLK, CEN, GWEN,
    input wire [7:0] WEN, A, D,
    output wire [7:0] Q,
    inout wire VDD, VSS
);
`ifndef GF180_ASIC
  reg [7:0] mem [0:255];
  reg [7:0] data_out;
  always @(posedge CLK) begin
    if (!CEN) begin
      if (GWEN) data_out <= mem[A];
      else mem[A] <= (mem[A] & WEN) | (D & ~WEN);
    end
  end
  assign Q = data_out;
`endif
endmodule
`endif

`default_nettype wire
