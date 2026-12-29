"""Builds every Top Deck model: python tools/blender/build_top_deck.py [edge props parked tank ramp rubble drops towers]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import deck_parts  # noqa: E402
import geo  # noqa: E402

RES = "maps/top_deck/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)

if __name__ == "__main__":
    for part in sys.argv[1:] or ["edge", "props", "parked", "tank", "ramp", "rubble", "drops", "towers"]:
        geo.export(os.path.normpath(os.path.join(OUT, part + ".glb")), getattr(deck_parts, part)(), RES + part + ".glb", part != "ramp")
