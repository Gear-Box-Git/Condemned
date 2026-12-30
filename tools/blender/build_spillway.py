"""Builds every Spillway model: python tools/blender/build_spillway.py [terrain dam gate pylon hall raft props drops scatter]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402, F401  (first: it brings bmesh)
import dam_parts  # noqa: E402
import dam_terrain  # noqa: E402
import geo  # noqa: E402

RES = "maps/spillway/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)
PARTS = ["terrain", "dam", "gate", "pylon", "hall", "raft", "props", "drops", "scatter"]

if __name__ == "__main__":
    for part in sys.argv[1:] or PARTS:
        if part == "scatter":
            dam_terrain.scatter()
            continue
        made = dam_terrain.make() if part == "terrain" else getattr(dam_parts, part)()
        geo.export(os.path.normpath(os.path.join(OUT, part + ".glb")), made, RES + part + ".glb", part in ("gate", "hall", "props"))
