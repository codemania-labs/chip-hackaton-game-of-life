"""
Checks L_main + register_board against the Python model (test/pyCA.py):
both rules (Brian's Brain, organic ripple), both modes (torus, bounded), random start boards,
and a rule switch in the middle of a run. Every cell is compared after every iteration.
"""
import random
import cocotb
from cocotb.triggers import ClockCycles
from pyCA import Grid, PyCA, READY, FIRING, DYING, BRAIN, RIPPLE, TORUS, BOUNDED

ROWS = 10
COLS = 10


async def reset(dut, mode, rule):
    dut.L_reset.value = 0
    dut.L_next_iter.value = 0
    dut.init.value = 0
    dut.init_write_q1.value = 0
    dut.L_mode.value = mode
    dut.L_rule_sel.value = rule
    dut.reset_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.reset_n.value = 1
    await ClockCycles(dut.clk, 5)


async def load(dut, grid):
    """Write a whole grid (states 0/1/2) into board0 through the write port."""
    dut.init.value = 1
    for row in range(ROWS):
        for col in range(COLS):
            v = grid.get(row, col)
            dut.init_row.value = row
            dut.init_col.value = col
            dut.init_write_data.value = int(v == FIRING)
            dut.init_write_q1.value = int(v == DYING)
            await ClockCycles(dut.clk, 1)
    dut.init.value = 0
    await ClockCycles(dut.clk, 1)  # let the last write land before anyone reads board0


def hw_grid(dut):
    q0 = dut.u_register_board.board0.value
    q1 = dut.u_register_board.board0_q1.value
    g = Grid(ROWS, COLS)
    for row in range(ROWS):
        for col in range(COLS):
            i = row * COLS + col
            g.set(row, col, int(q0[i]) | (int(q1[i]) << 1))
    return g


async def step(dut):
    dut.L_next_iter.value = 1
    await ClockCycles(dut.clk, 5)
    dut.L_next_iter.value = 0
    await dut.L_idle.rising_edge


def check(dut, sim, label, i):
    got, exp = hw_grid(dut), sim.get_grid()
    if not got.equal(exp):
        print("verilog:"); got.print()
        print("python:"); exp.print()
    assert got.equal(exp), f"{label}: iteration {i} differs from the Python model"


def random_grid(rng, density, allow_dying):
    g = Grid(ROWS, COLS)
    for row in range(ROWS):
        for col in range(COLS):
            r = rng.random()
            if r < density:
                g.set(row, col, FIRING)
            elif allow_dying and r < 1.5 * density:
                g.set(row, col, DYING)
    return g


@cocotb.test(timeout_time=2000, timeout_unit="ms")
async def test_rules(dut):
    rng = random.Random(2026)
    for rule in (BRAIN, RIPPLE):
        for mode in (TORUS, BOUNDED):
            label = f"{'brain' if rule == BRAIN else 'ripple'}/{'torus' if mode == TORUS else 'bounded'}"
            for trial in range(2):
                grid = random_grid(rng, 0.3, allow_dying=(rule == BRAIN))
                await reset(dut, mode, rule)
                await load(dut, grid)
                sim = PyCA(grid, mode, rule)
                check(dut, sim, label, 0)
                for i in range(1, 16):
                    await step(dut)
                    sim.advance()
                    check(dut, sim, label, i)
                dut._log.info(f"{label} trial {trial}: 15 iterations match")


@cocotb.test(timeout_time=2000, timeout_unit="ms")
async def test_rule_switch(dut):
    """Brian's Brain for a while (leaves dying cells), then switch to ripple and back."""
    rng = random.Random(7)
    grid = random_grid(rng, 0.25, allow_dying=True)
    await reset(dut, TORUS, BRAIN)
    await load(dut, grid)
    sim = PyCA(grid, TORUS, BRAIN)
    for i, rule in enumerate([BRAIN] * 6 + [RIPPLE] * 6 + [BRAIN] * 6, start=1):
        dut.L_rule_sel.value = rule
        sim.rule = rule
        await step(dut)
        sim.advance()
        check(dut, sim, f"switch (rule {rule})", i)
    dut._log.info("rule switching: 18 iterations match")
