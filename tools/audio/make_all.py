"""Build every sound in assets/audio, or just some: python3 make_all.py [engines loops ...]

Needs python3 with numpy and scipy, and ffmpeg with libvorbis. Makers run side by side,
about two minutes on four cores. Afterwards
run check.py, then `godot --headless --import`.
"""
import sys
from concurrent.futures import ProcessPoolExecutor

import cars
import demolition
import engines
import impacts
import loops
import materials
import music
import places
import songs
import stingers
import weapons
import weapons_more
import weapons_new

ALL = {m.__name__: m for m in (
    engines, loops, impacts, weapons, weapons_more, weapons_new, demolition, stingers, cars, music)}
# The slow ones, cut into parts.
PARTS = {"materials": (materials.build, materials.KINDS), "places": (places.build, places.ALL.values()),
         "songs": (lambda name: songs.SONGS[name](), songs.SONGS)}


def run(job):
    name, part = job
    if part is None:
        ALL[name].main()
    else:
        PARTS[name][0](list(PARTS[name][1])[part])


if __name__ == "__main__":
    jobs = []
    for one in sys.argv[1:] or [*PARTS, *ALL]:
        jobs += [(one, None)] if one in ALL else [(one, k) for k in range(len(PARTS[one][1]))]
    with ProcessPoolExecutor() as pool:
        list(pool.map(run, jobs))
