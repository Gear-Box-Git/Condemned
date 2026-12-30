"""Builds every Final Call model: python tools/blender/build_final_call.py [tower liner tanks cargo props]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402

RES = "maps/final_call/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)


def save(name, objects):
    geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", True)


def tower():
    import air_tower
    save("tower", air_tower.make())


def liner():
    import air_liner
    save("liner", air_liner.make())


def tanks():
    import air_tanks
    save("tanks", air_tanks.make())


def cargo():
    import air_cargo
    save("cargo", air_cargo.make())


def props():
    import air_props
    for name, objects in air_props.make().items():
        save(name, objects)


if __name__ == "__main__":
    for part in sys.argv[1:] or ["tower", "liner", "tanks", "cargo", "props"]:
        globals()[part]()
