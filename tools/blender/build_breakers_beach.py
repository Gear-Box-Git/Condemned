"""Builds every Breaker's Beach model:
python tools/blender/build_breakers_beach.py [ship bridge crane props loot ground]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402

RES = "maps/breakers_beach/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)


def save(name, objects, lods=True):
    geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", lods)


def ship():
    import beach_ship
    save("ship", beach_ship.make())


def bridge():
    import beach_bridge
    save("bridge", beach_bridge.make())


def crane():
    import beach_crane
    save("crane", beach_crane.make())


def props():
    import beach_props
    for name, objects in beach_props.make().items():
        save(name, objects)


def loot():
    import beach_loot
    save("loot", beach_loot.make())


def ground():
    import beach_ground
    save("ground", beach_ground.make(), False)


if __name__ == "__main__":
    for part in sys.argv[1:] or ["ship", "bridge", "crane", "props", "loot", "ground"]:
        globals()[part]()
