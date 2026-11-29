# Draft PR: Explore IHP SRAM cell storage

The current 15x15 game stores three bits per cell in flip-flop arrays. This experiment adds an isolated wrapper for the IHP 256x8 single-port SRAM and a functional stand-in testbench for cell-addressed reads and masked writes.

**Draft only: the wrapper is not connected to the game and does not reduce its area.** The SRAM is synchronous and single-port, unlike the existing board interface. Neighbour buffering and sequencing, VGA arbitration, initialization, PDK views, physical integration and full regression remain to be implemented before this can be merged as a working SRAM design.

Validation: Vivado `xvlog` parsed both SystemVerilog files. `xelab` failed compiling generated C (XSIM 43-3409), so the testbench has not run. No IHP synthesis, timing, GDS, DRC, LVS or Tiny Tapeout precheck has been run.
