"""Builds every Whiteout model: python tools/blender/build_whiteout.py [snow trees chalets wreckage cable props drops]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import snow_parts  # noqa: E402
import geo  # noqa: E402

RES = "maps/whiteout/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)

if __name__ == "__main__":
    for name, objects in snow_parts.make().items():
        if len(sys.argv) < 2 or name in sys.argv[1:]:
            geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", True)
