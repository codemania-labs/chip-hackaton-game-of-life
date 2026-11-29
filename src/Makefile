IVERILOG = iverilog
FLAGS    = -g2012
.PHONY: simulate_sim_speed
simulate_sim_speed:
	$(IVERILOG) $(FLAGS) -o sim.out sim_speed.sv tb_sim_speed.sv
	./sim.out

.PHONY: simulate_next_iter_countdown
simulate_next_iter_countdown:
	$(IVERILOG) $(FLAGS) -o sim.out sim_speed.sv next_iter_countdown.sv tb_next_iter_countdown.sv
	./sim.out

.PHONY: simulate_project_controller
simulate_project_controller:
	$(IVERILOG) $(FLAGS) -o sim.out project_controller.sv tb_project_controller.sv
	./sim.out

.PHONY: clean
clean:
	rm -f sim.out tb_sim_speed.vcd tb_next_iter_countdown.vcd tb_project_controller.vcd
