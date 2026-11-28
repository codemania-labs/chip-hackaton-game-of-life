# Deel Sieben, logica
# Elegentere syntax van Claude Opus 5
# simuleer iets door bv. "make simulate L_controller" (in src/logica)
# verwijder temp output via "make clean" (in src/logica)

IVERILOG = iverilog
FLAGS    = -g2012

MODULES = L_rowcol_counter L_decider L_controller

# the RTL lives in src/ (one level up); the rule modules are needed by L_decider
SRC = ..
RULES = $(SRC)/brain_logic.v $(SRC)/ripple_logic.v

simulate_%:
	$(IVERILOG) $(FLAGS) -s tb_$* -o sim_$*.out $(sort $(SRC)/L_controller.sv $(SRC)/$*.sv) $(RULES) tb_$*.sv
	./sim_$*.out

.PHONY: simulate_all
simulate_all: $(addprefix simulate_,$(MODULES))

.PHONY: simulate_L_main
simulate_L_main:
	$(MAKE) -f Makefile.cocotb

.PHONY: clean
clean:
	rm -f sim*.out tb_L_*.vcd
	$(MAKE) -f Makefile.cocotb clean