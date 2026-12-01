import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, Timer

@cocotb.test()
async def reset_and_controls(dut):
    cocotb.start_soon(Clock(dut.clk, 40, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0  # accelerated simulation uses the TESTING parameter
    dut.uio_in.value = 0
    # Assert reset after time zero so the SRAM model observes CEN going high.
    await Timer(1, unit="ns")
    dut.reset_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.reset_n.value = 1
    await ClockCycles(dut.clk, 20)
    assert int(dut.uio_oe.value) == 0
    controller = getattr(dut.user_project, "u_project_controller", None)
    # The board is loaded right after reset; Start/Stop only run and pause it,
    # the reset button loads a new board and leaves the game stopped.
    for button, expected_running, wait_cycles in (
        (5, 1, 0), (0, 0, 0), (5, 1, 0), (3, 0, 0)
    ):
        dut.ui_in.value = 1 << button
        await ClockCycles(dut.clk, 30)
        dut.ui_in.value = 0
        await ClockCycles(dut.clk, 30 + wait_cycles)
        if controller is not None:
            assert int(controller.running.value) == expected_running
    assert int(dut.uio_out.value) == 0
