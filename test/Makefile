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
	$(SRC_DIR)/L_datapath.sv \
	$(SRC_DIR)/L_decider.sv \
	$(SRC_DIR)/L_main.sv \
	$(SRC_DIR)/L_rowcol_counter.sv \
	$(SRC_DIR)/register_board.sv \
	$(SRC_DIR)/vga.sv \
	$(SRC_DIR)/vga_get_cell_idx.sv \
	$(SRC_DIR)/vga_get_cell_type.sv \
	$(SRC_DIR)/vga_get_pixel_color.sv \
	$(SRC_DIR)/vga_hvsync_generator.sv \
	$(SRC_DIR)/Input.sv \
	$(SRC_DIR)/Debouncer.sv \
	$(SRC_DIR)/Edge_detection.sv \
	$(SRC_DIR)/project.sv

ifneq ($(GATES),yes)

# RTL simulation:
SIM_BUILD        = sim_build/rtl
VERILOG_SOURCES += $(PROJECT_SOURCES)

else

# Gate level simulation:
SIM_BUILD        = sim_build/gl
PDK_PATH        := $(shell find $(PDK_ROOT) -maxdepth 5 -type d -name $(PDK) 2>/dev/null | head -1)
COMPILE_ARGS    += -DGL_TEST
COMPILE_ARGS    += -DFUNCTIONAL
COMPILE_ARGS    += -DUSE_POWER_PINS
COMPILE_ARGS    += -DSIM
COMPILE_ARGS    += -DUNIT_DELAY=\#1
VERILOG_SOURCES += $(PDK_PATH)/libs.ref/sky130_fd_sc_hd/verilog/primitives.v
VERILOG_SOURCES += $(PDK_PATH)/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v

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

# Extend cocotb's clean target to also remove build artifacts
.PHONY: clean
clean::
	rm -rf sim_build/ __pycache__/ results.xml tb.fst tb.gtkw output/
