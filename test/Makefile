# Makefile
# See https://docs.cocotb.org/en/stable/quickstart.html for more info

# Defaults
SIM             ?= icarus
FST             ?= -fst # Use more efficient FST format

# Pass WAVES=yes to dump an FST waveform (tb.fst) of the run.
# Dumping slows the simulation down a lot, so it is off by default.
ifeq ($(WAVES),yes)
PLUSARGS += +WAVES
endif
TOPLEVEL_LANG   ?= verilog
SRC_DIR          = $(PWD)/../src
VERILOG_INCLUDE_DIRS += $(SRC_DIR)

# RTL sources needed for the top-level design (all flat in src/ since the
# "prepare for vga playground" commit; same list as info.yaml).
# Order matters: sim_speed_pkg and mode_pkg (in L_controller.sv) must come
# before anything that references them (e.g. project_datapath.sv).
PROJECT_SOURCES := \
	$(SRC_DIR)/sim_speed.sv \
	$(SRC_DIR)/L_controller.sv \
	$(SRC_DIR)/next_iter_countdown.sv \
	$(SRC_DIR)/project_controller.sv \
	$(SRC_DIR)/project_datapath.sv \
	$(SRC_DIR)/brain_logic.v \
	$(SRC_DIR)/ripple_logic.v \
	$(SRC_DIR)/L_decider.sv \
	$(SRC_DIR)/sram_board.sv \
	$(SRC_DIR)/game_of_life_ctrl.sv \
	$(SRC_DIR)/vga.sv \
	$(SRC_DIR)/vga_get_cell_idx.sv \
	$(SRC_DIR)/vga_get_pixel_color.sv \
	$(SRC_DIR)/vga_hvsync_generator.sv \
	$(SRC_DIR)/Input.sv \
	$(SRC_DIR)/project.sv

# Behavioural model of the IHP SRAM macro (test/sram_model, from the IHP Open PDK). It stands in
# for src/sram_bb.v (the blackbox used for synthesis) in RTL and gate level simulation.
SRAM_MODEL := \
	$(PWD)/sram_model/RM_IHPSG13_1P_core_behavioral_bm_bist.v \
	$(PWD)/sram_model/RM_IHPSG13_1P_256x16_c2_bm_bist.v
COMPILE_ARGS    += -DFUNCTIONAL

ifneq ($(GATES),yes)

# RTL simulation:
SIM_BUILD        = sim_build/rtl
VERILOG_SOURCES += $(PROJECT_SOURCES) $(SRAM_MODEL)

else

# Gate level simulation:
SIM_BUILD        = sim_build/gl
COMPILE_ARGS    += -DGL_TEST
COMPILE_ARGS    += -DSIM
# Cell models for the IHP PDK in $(PDK) (same as TinyTapeout/ttihp-verilog-template)
PDK             ?= ihp-sg13g2
PDK_CELL_PREFIX  = $(patsubst ihp-%,%,$(PDK))
PDK_LIBS_REF     = $(PDK_ROOT)/$(PDK)/libs.ref
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_io/verilog/$(PDK_CELL_PREFIX)_io.v
# Newer PDK versions ship the UDP (user-defined primitive) models in a separate file
VERILOG_SOURCES += $(wildcard $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_udp.v)
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_stdcell.v

VERILOG_SOURCES += $(SRAM_MODEL)

# This gets copied in by the GDS action workflow
VERILOG_SOURCES += $(PWD)/gate_level_netlist.v

endif

# Include the testbench sources:
VERILOG_SOURCES += $(PWD)/tb.sv
TOPLEVEL         = tb

# List test modules to run, separated by commas !NO SPACES! and without the .py suffix:
COCOTB_TEST_MODULES = test

# Include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim

.PHONY: verify_preview
verify_preview:
	mkdir -p $(SIM_BUILD)
	iverilog -g2012 -DFUNCTIONAL -s tb_seed_preview -o $(SIM_BUILD)/tb_seed_preview.vvp $(PROJECT_SOURCES) $(SRAM_MODEL) tb_seed_preview.sv
	vvp $(SIM_BUILD)/tb_seed_preview.vvp

# Extend cocotb's clean target to also remove build artifacts
.PHONY: clean
clean::
	rm -rf sim_build/ __pycache__/ results.xml tb.fst tb.gtkw output/
