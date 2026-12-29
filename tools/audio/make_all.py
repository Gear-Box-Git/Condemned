"""Build every sound in assets/audio, or just some: python3 make_all.py [engines loops ...]

Needs python3 with numpy and scipy, and ffmpeg with libvorbis. About a minute. Afterwards
run check.py, then `godot --headless --import`.
"""
import sys

import demolition
import engines
import impacts
import loops
import music
import stingers
import weapons

ALL = {m.__name__: m for m in (engines, loops, impacts, weapons, demolition, stingers, music)}

if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name].main()
