import cocotb
from cocotb.triggers import Timer

H_DISPLAY = 640
V_DISPLAY = 480

# Typical full VGA frame extents (visible + blanking), used to test
# that out-of-display positions are safely clamped to (0, 0).
H_TOTAL = 800
V_TOTAL = 525


@cocotb.test()
async def basic_cells(dut):
    """Basic checks for vga_get_cell_idx at a few positions, including
    blanking-region positions that must be clamped to (0, 0), and now
    also verifying pixel_col_offset / pixel_row_offset."""

    num_cols = getattr(dut, "NUM_COLS", None)
    num_rows = getattr(dut, "NUM_ROWS", None)
    num_cols = num_cols.value.to_unsigned() if num_cols is not None else 10
    num_rows = num_rows.value.to_unsigned() if num_rows is not None else 10

    # Square cells, grid centred on the screen (black bars where it doesn't fill it)
    cell_size = min(H_DISPLAY // num_cols, V_DISPLAY // num_rows)
    cell_width = cell_height = cell_size
    grid_x = (H_DISPLAY - num_cols * cell_size) // 2
    grid_y = (V_DISPLAY - num_rows * cell_size) // 2

    async def check(h, v, display_on, name):
        dut.hpos.value = h
        dut.vpos.value = v
        dut.display_on.value = display_on
        await Timer(1, unit="ns")

        col = dut.col_idx.value.to_unsigned()
        row = dut.row_idx.value.to_unsigned()
        col_off = dut.pixel_col_offset.value.to_unsigned()
        row_off = dut.pixel_row_offset.value.to_unsigned()
        in_grid = int(dut.in_grid.value)

        exp_in_grid = int(
            bool(display_on)
            and grid_x <= h < grid_x + num_cols * cell_size
            and grid_y <= v < grid_y + num_rows * cell_size
        )
        assert in_grid == exp_in_grid, f"{name}: in_grid={in_grid}, expected {exp_in_grid}"
        if exp_in_grid:
            exp_col = (h - grid_x) // cell_width
            exp_row = (v - grid_y) // cell_height
            exp_col_off = (h - grid_x) % cell_width
            exp_row_off = (v - grid_y) % cell_height
        else:
            exp_col = 0
            exp_row = 0
            exp_col_off = 0
            exp_row_off = 0

        assert col == exp_col, f"{name}: col_idx={col}, expected {exp_col}"
        assert row == exp_row, f"{name}: row_idx={row}, expected {exp_row}"
        assert (
            col < num_cols
        ), f"{name}: col_idx={col} out of range (num_cols={num_cols})"
        assert (
            row < num_rows
        ), f"{name}: row_idx={row} out of range (num_rows={num_rows})"
        assert (
            col_off == exp_col_off
        ), f"{name}: pixel_col_offset={col_off}, expected {exp_col_off}"
        assert (
            row_off == exp_row_off
        ), f"{name}: pixel_row_offset={row_off}, expected {exp_row_off}"
        assert col_off < cell_width, f"{name}: pixel_col_offset={col_off} out of range"
        assert row_off < cell_height, f"{name}: pixel_row_offset={row_off} out of range"

    gx, gy = grid_x, grid_y
    cocotb.log.info("screen top-left (in the bar when the grid is narrower than the screen)")
    await check(0, 0, 1, "screen top-left")
    cocotb.log.info("last bar pixel before the grid")
    await check(max(gx - 1, 0), gy, 1, "left bar edge")
    cocotb.log.info("grid top-left")
    await check(gx, gy, 1, "grid top-left")
    cocotb.log.info("edge col0")
    await check(gx + cell_width - 1, gy, 1, "edge col0")
    cocotb.log.info("start col1")
    await check(gx + cell_width, gy, 1, "start col1")
    cocotb.log.info("mid-cell offset")
    await check(
        gx + cell_width * 3 + 17, gy + cell_height * 2 + 9, 1, "mid-cell offset (3,2)+(17,9)"
    )
    cocotb.log.info("edge row0")
    await check(gx, gy + cell_height - 1, 1, "edge row0")
    cocotb.log.info("start row1")
    await check(gx, gy + cell_height, 1, "start row1")
    cocotb.log.info("middle (3, 2)")
    await check(gx + 3 * cell_width, gy + 2 * cell_height, 1, "middle (3,2)")
    cocotb.log.info("grid bottom-right")
    await check(gx + num_cols * cell_size - 1, gy + num_rows * cell_size - 1, 1, "grid bottom-right")
    cocotb.log.info("first bar pixel after the grid")
    await check(gx + num_cols * cell_size, gy, 1, "right bar edge")
    cocotb.log.info("screen bottom-right")
    await check(H_DISPLAY - 1, V_DISPLAY - 1, 1, "screen bottom-right")

    cocotb.log.info("horizontal blanking (display_on low, hpos in blanking)")
    await check(H_DISPLAY + 10, 0, 0, "h-blanking")
    cocotb.log.info("vertical blanking (display_on low, vpos in blanking)")
    await check(0, V_DISPLAY + 10, 0, "v-blanking")
    cocotb.log.info("full blanking corner (max hpos/vpos)")
    await check(H_TOTAL - 1, V_TOTAL - 1, 0, "full-blanking-corner")
    cocotb.log.info("display_on high but hpos out of visible range (edge case)")
    await check(H_DISPLAY + 5, 0, 1, "display_on-high-but-hpos-oob")
    cocotb.log.info("display_on high but vpos out of visible range (edge case)")
    await check(0, V_DISPLAY + 5, 1, "display_on-high-but-vpos-oob")
