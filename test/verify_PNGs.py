from PIL import Image
import numpy as np
from pyCA import Grid, PyCA, FIRING, BRAIN, RIPPLE
from pathlib import Path

# Voornamelijk geschreven door Sieben, hulp van Claude en Gemini voor syntax met png's
# Verifies that the PNGs generated from the VGA output follow the chip's rules (Brian's Brain, organic ripple)
# The VGA only shows the firing bit (white); dying cells look like ready cells (black). The model (pyCA) keeps
# track of the dying cells itself, and only the firing bit is compared with the screen.
# moet opgeroepen worden in een andere file (test.py)
# run door eerst 'cd test' en dan 'python verify_PNGs.py'


# kijkt of the png een bepaalde kleur bevat
# kleur meegeven als tuple (R, G, B)
def includes_color(png_path, color):
    with Image.open(png_path) as png:

        color_counts = png.getcolors() # returns array van (count, color)

        colors = [t[1] for t in color_counts]

        return (color in colors)


def png_to_grid(png_path, ROWS, COLS):
    with Image.open(png_path) as png:
        arr = np.array(png)

    height = 480
    width = 640
    cell_height = height // ROWS
    cell_width = width // COLS


    g = Grid(ROWS, COLS) # geïnitialiseerd op allemaal nullen

    for x in range(0, height, cell_height):
        for y in range(0, width, cell_width):
            # extract 16x16 block slice
            block = arr[x : x + cell_height, y : y + cell_width]

            # check if all pixels in the block equal the top-left pixel
            if not np.all(block == block[0, 0]):
                print(f"WARNING: vierkant lijkt niet-uniform op rij {int(x/cell_height)}, kolom {int(y/cell_width)}")
                #raise ValueError(f"{png_path}: niet-uniform vierkant op rij {int(x/square_size)}, kolom {int(y/square_size)} (bekijk zelf de png)")

            if np.array_equal(block[0, 0], (255, 255, 255)): # wit
                g.set(int(x/cell_height), int(y/cell_width), 1)
            elif not np.array_equal(block[0, 0], (0, 0, 0)): # zwart
                raise ValueError(f"{png_path}: bevat andere kleuren dan wit of zwart op rij {int(x/cell_height)}, kolom {int(y/cell_width)} (bekijk zelf de png)")

    return g


def visible(grid):
    """What the VGA shows: 1 for firing cells, 0 for ready and dying cells."""
    g = Grid(grid.get_rows(), grid.get_cols())
    for row in range(grid.get_rows()):
        for col in range(grid.get_cols()):
            g.set(row, col, int(grid.get(row, col) == FIRING))
    return g


def verify_PNGs(folder_path, mode, ROWS, COLS, switch_to_ripple=False):
    """Check every frame against the model. The run starts with Brian's Brain (rule switch = 0).
    With switch_to_ripple=True the test flips the rule switch during the run: the frame where the
    switch takes effect isn't known exactly, so one change from Brian's Brain to ripple is allowed
    (the two rules give different results on every frame of the test pattern), and it must happen."""
    folder_path = Path(folder_path)
    sim_starting = True
    frame_count = 1
    rule = BRAIN

    pngs = sorted(folder_path.glob('vga_screen_capture_*.png'))

    if len(pngs) == 0:
        raise AssertionError("geen PNG's gevonden")

    for png in pngs:
        print(png.name)

        if(sim_starting):
            if not includes_color(png, (0, 0, 255)): # frames met blauw hebben een cursor
                sim_starting = False

                # cells set by hand are firing or ready, never dying
                grid = png_to_grid(png, ROWS, COLS)
                model = PyCA(grid, mode, rule)

        else:
            current_grid = png_to_grid(png, ROWS, COLS)
            expected = visible(model.peek(rule))

            if not current_grid.equal(expected) and switch_to_ripple and rule == BRAIN                     and current_grid.equal(visible(model.peek(RIPPLE))):
                rule = RIPPLE
                print(f"frame {frame_count}: rule switch to organic ripple took effect")
                expected = current_grid

            print(f"frame {frame_count} ({'brain' if rule == BRAIN else 'ripple'})")
            frame_count += 1

            if not current_grid.equal(expected):
                print("gekregen grid")
                current_grid.print()
                print("verwacht grid")
                expected.print()
                print("deze test neemt aan dat de simulatie elke frame geüpdate wordt")
                raise AssertionError(f"{png}: resultaat is algoritmisch fout (bekijk zelf de png)")

            model.rule = rule
            model.advance()

    if frame_count == 1:
        raise AssertionError("geen frames na de start gevonden")
    if switch_to_ripple and rule != RIPPLE:
        raise AssertionError("the rule switch to organic ripple never showed up in the frames")

    print("Algoritmische verificatie van png's complete!")


# danku Claude
if __name__ == "__main__":
    verify_PNGs("output", 0, 10, 10)