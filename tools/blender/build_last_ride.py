"""Builds every Last Ride model: python tools/blender/build_last_ride.py [wheel coaster carousel props]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402

RES = "maps/last_ride/models/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES)


def save(name, objects):
    geo.export(os.path.normpath(os.path.join(OUT, name + ".glb")), objects, RES + name + ".glb", True)


def wheel():
    import fair_wheel
    save("wheel", fair_wheel.make())


def coaster():
    import fair_coaster
    save("coaster", fair_coaster.make())


def carousel():
    import fair_carousel
    save("carousel", fair_carousel.make())


def props():
    import fair_props
    for name, objects in fair_props.make().items():
        save(name, objects)


if __name__ == "__main__":
    for part in sys.argv[1:] or ["wheel", "coaster", "carousel", "props"]:
        globals()[part]()
