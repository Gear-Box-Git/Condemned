"""Join screenshots into one sheet: sheet.py OUT.jpg COLUMNS WIDTH IN..."""
import sys
from PIL import Image

out, cols, width, files = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
shots = [Image.open(f).convert("RGB") for f in files]
size = (width, width * shots[0].height // shots[0].width)
rows = -(-len(shots) // cols)
sheet = Image.new("RGB", (size[0] * cols, size[1] * rows))
for i, shot in enumerate(shots):
    sheet.paste(shot.resize(size), ((i % cols) * size[0], (i // cols) * size[1]))
sheet.save(out, quality=88)
