"""Builds every Blast Pit model: python tools/blender/build_blast_pit.py [terrain rocks conveyor truck props]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402

RES = "maps/blast_pit/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)


def save(name, objects, lods=True):
    geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", lods)


def terrain():
    import pit_terrain
    save("terrain", pit_terrain.make(), False)


def rocks():
    import pit_rocks
    save("rocks", pit_rocks.make())


def conveyor():
    import pit_conveyor
    save("conveyor", pit_conveyor.make())


def truck():
    import pit_truck
    save("truck", pit_truck.make())


def props():
    import pit_props
    for name, objects in pit_props.make().items():
        save(name, objects)


if __name__ == "__main__":
    for part in sys.argv[1:] or ["terrain", "rocks", "conveyor", "truck", "props"]:
        globals()[part]()
