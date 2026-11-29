# IHP SRAM storage experiment (not integrated)

This prototype exercises the pinout of the IHP `RM_IHPSG13_1P_256x8_c3_bm_bist` SRAM. Each address holds three independently maskable state bits. Reads and writes are sampled on a rising edge. `read_valid` marks the SRAM output following a read; writes do not produce a read result. The SRAM is not reset: the caller must initialize every address it uses before reading it.

This is **not a working SRAM version of the game**. Nothing under `experiment/` is included in `info.yaml` or connected to the game. In particular, the existing board exposes parallel neighbours, serial shifting, asynchronous VGA lookup and a parallel initialization. A single-port synchronous SRAM cannot directly implement that interface. An integration must add a sequencer, neighbour/row buffers, initialization and VGA arbitration and check the four rules, torus/bounded edges and reset behavior. It must also supply a macro-specific LibreLane configuration, PDK views, placement and power grid, and pass timing, DRC, LVS and Tiny Tapeout precheck. No area saving is established by this experiment.

The testbench includes a simplified SRAM stand-in, not the official IHP timing model. It is intentionally isolated so it cannot be mistaken for the real macro. Validate against the correct PDK model and datasheet before integration.

From a shell with Icarus Verilog:

```sh
iverilog -g2012 -s tb_sram_cells -o /tmp/tb_sram_cells experiment/sram_cells.sv experiment/tb_sram_cells.sv
vvp /tmp/tb_sram_cells
```

On this workstation `xvlog` accepted both files, but `xelab` failed compiling its generated C file (XSIM 43-3409); the simulation did not execute.

Macro source: https://github.com/IHP-GmbH/IHP-Open-PDK/blob/main/ihp-sg13g2/libs.ref/sg13g2_sram/verilog/RM_IHPSG13_1P_256x8_c3_bm_bist.v
