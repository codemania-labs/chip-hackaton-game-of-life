import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

@cocotb.test()
async def monochrome_and_blanking(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.reset_n.value = 0
    dut.display_on.value = 0
    dut.cell_memory.value = 0
    await RisingEdge(dut.clk)
    dut.reset_n.value = 1
    for display, cell in ((0, 0), (0, 1), (1, 0), (1, 1)):
        dut.display_on.value = display
        dut.cell_memory.value = cell
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        expected = 3 if display and cell else 0
        assert [int(dut.R.value), int(dut.G.value), int(dut.B.value)] == [expected] * 3
