import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

@cocotb.test()
async def reset_and_controls(dut):
    cocotb.start_soon(Clock(dut.clk, 40, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 1 << 4  # shortened debounce
    dut.uio_in.value = 0
    dut.reset_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.reset_n.value = 1
    await ClockCycles(dut.clk, 20)
    assert int(dut.uio_oe.value) == 0
    # The first preview is filled in vertical blanking.
    await ClockCycles(dut.clk, 384_200)
    controller = getattr(dut.user_project, "u_project_controller", None)
    for button, expected_running in ((5, 1), (0, 0), (5, 0)):
        dut.ui_in.value = (1 << 4) | (1 << button)
        await ClockCycles(dut.clk, 30)
        dut.ui_in.value = 1 << 4
        await ClockCycles(dut.clk, 30)
        if controller is not None:
            assert int(controller.running.value) == expected_running
    await ClockCycles(dut.clk, 420_000)
    if controller is not None:
        assert int(controller.running.value) == 1
    dut.ui_in.value = (1 << 4) | (1 << 3)
    await ClockCycles(dut.clk, 30)
    if controller is not None:
        assert int(controller.running.value) == 0
    assert int(dut.uio_out.value) == 0
