"""Builds every Old Town model: /opt/tools/bpy/bin/python tools/blender/build_old_town.py [part ...]
Parts: buildings props crane chimney block gas."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402

RES = "maps/old_town/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)


def save(name, objects, lods=False):
    geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", lods)


def buildings():
    import town_buildings
    for name, g in town_buildings.make_all().items():
        save(name, {name: g})


def props():
    import town_props
    for name, objects in town_props.make_all().items():
        save(name, objects)


def crane():
    import town_crane
    save("crane", town_crane.make())


def chimney():
    import town_chimney
    save("chimney", town_chimney.make())
    save("chimney_bits", town_chimney.bits())


def block():
    import town_block
    save("block_b", town_block.make())


def gas():
    import town_gas
    save("gas_main", town_gas.make())


if __name__ == "__main__":
    for part in sys.argv[1:] or ["buildings", "props", "crane", "chimney", "block", "gas"]:
        globals()[part]()
