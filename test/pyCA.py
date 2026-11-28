"""
Python reference model of the chip's cellular automaton, used to check the Verilog from outside
(test/verify_PNGs.py for the VGA frames, src/logica/test_L_main.py for the logic + register board).

Cell states:  READY = 0, FIRING = 1, DYING = 2   (in hardware: {q1, q0} = 00, 01, 10)

Rules (rule = BRAIN or RIPPLE):
  Brian's Brain:  ready -> firing if exactly 2 of the 8 neighbours are firing, firing -> dying, dying -> ready
  organic ripple: new = (Q ^ N) & (W | ~SE), with Q, N, W, SE = "is firing" of the cell and its
                  north, west and south-east neighbour. There is no dying state in this rule.
Modes: TORUS = 0 (edges wrap around), BOUNDED = 1 (cells outside the board count as ready)
North = row - 1, west = col - 1 (row 0 is the top of the screen).
"""

READY, FIRING, DYING = 0, 1, 2
BRAIN, RIPPLE = 0, 1
TORUS, BOUNDED = 0, 1


class Grid:

    def __init__(self, rows, cols):
        self.grid = [[READY for _ in range(cols)] for _ in range(rows)]
        self.rows = rows
        self.cols = cols

    def set(self, row, col, value):
        self.grid[row][col] = value

    def get_rows(self):
        return self.rows

    def get_cols(self):
        return self.cols

    def get(self, row, col):
        return self.grid[row][col]

    def equal(self, grid2):
        return all(self.grid[r][c] == grid2.get(r, c) for r in range(self.rows) for c in range(self.cols))

    def get_copy(self):
        grid_copy = Grid(self.rows, self.cols)
        grid_copy.grid = [row[:] for row in self.grid]
        return grid_copy

    def print(self):
        for row in self.grid:
            print(" ".join(".*o"[v] for v in row))  # . ready, * firing, o dying


class PyCA:

    def __init__(self, grid, mode=TORUS, rule=BRAIN):
        self.grid = grid.get_copy()
        self.rows = grid.get_rows()
        self.cols = grid.get_cols()
        self.mode = mode
        self.rule = rule
        self.iteration = 0

    def get_grid(self):
        return self.grid.get_copy()

    def firing(self, row, col):
        """1 if the cell at (row, col) is firing, with torus wrap or bounded edges."""
        if self.mode == BOUNDED and not (0 <= row < self.rows and 0 <= col < self.cols):
            return 0
        return int(self.grid.get(row % self.rows, col % self.cols) == FIRING)

    def next_state(self, row, col, rule=None):
        rule = self.rule if rule is None else rule
        state = self.grid.get(row, col)
        if rule == BRAIN:
            if state == FIRING:
                return DYING
            if state == DYING:
                return READY
            count = sum(self.firing(row + dr, col + dc)
                        for dr in (-1, 0, 1) for dc in (-1, 0, 1) if (dr, dc) != (0, 0))
            return FIRING if count == 2 else READY
        q = int(state == FIRING)
        n = self.firing(row - 1, col)
        w = self.firing(row, col - 1)
        se = self.firing(row + 1, col + 1)
        return FIRING if (q ^ n) & (w | (1 - se)) else READY

    def peek(self, rule=None):
        """The next grid with the given rule, without advancing."""
        nxt = Grid(self.rows, self.cols)
        for r in range(self.rows):
            for c in range(self.cols):
                nxt.set(r, c, self.next_state(r, c, rule))
        return nxt

    def advance(self, iterations=1):
        for _ in range(iterations):
            self.iteration += 1
            self.grid = self.peek()
