"""Writes assets/materials/NAME.tres for the shared shaders."""
import os

HERE = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "materials")
T = "res://assets/textures/%s.webp"


def material(name, shader, textures, **params):
    ext = [("Shader", "res://assets/materials/%s.gdshader" % shader, "shader")]
    ext += [("Texture2D", T % f, k) for k, f in textures.items()]
    out = ["[gd_resource type=\"ShaderMaterial\" format=3]", ""]
    for i, (kind, path, _) in enumerate(ext):
        out.append('[ext_resource type="%s" path="%s" id="%d"]' % (kind, path, i))
    out += ["", "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("0")']
    for i, (_, _, key) in enumerate(ext[1:], 1):
        out.append('shader_parameter/%s = ExtResource("%d")' % (key, i))
    for k, v in params.items():
        if isinstance(v, tuple):
            v = "Color(%s, 1)" % ", ".join("%.4g" % (c / 255.0) for c in v)
        out.append("shader_parameter/%s = %s" % (k, v))
    with open(os.path.join(HERE, name + ".tres"), "w") as f:
        f.write("\n".join(out) + "\n")


def surface(name, metres, albedo=None, relief=None, coat=None, crack=None, **params):
    tex = {"albedo_tex": (albedo or name) + "_a", "normal_tex": (relief or name) + "_n",
           "orm_tex": (relief or name) + "_orm", "grime_tex": "grime"}
    if coat:
        tex["coat_tex"] = "plaster_a"
        params["coat"], params["coat_colour"] = coat
    if crack:
        tex["crack_tex"] = crack
    material(name, "surface", tex, metres=float(metres), **params)


if __name__ == "__main__":
    wall = dict(relief="brick", splash=0.8, blotch=0.4, runs=0.35)
    surface("brick_red", 4, **wall)
    surface("brick_cream", 4, **wall)
    surface("brick_dark", 4, **wall)
    surface("plaster_flaking", 4, albedo="brick_red", coat=(0.53, (158, 178, 184)), **wall)
    surface("plaster_mint", 4, albedo="brick_red", coat=(0.56, (178, 190, 172)), **wall)
    surface("plaster_ochre", 4, albedo="brick_red", coat=(0.55, (206, 172, 122)), **wall)
    surface("stone_trim", 2, blotch=0.3, runs=0.45)
    surface("kerb", 2, blotch=0.25, runs=0.0)
    surface("paving", 4, tint=(255, 250, 240), blotch=0.4, runs=0.0)
    surface("concrete", 3, blotch=0.4, runs=0.4, splash=0.3)
    surface("roof_felt", 4, blotch=0.5, runs=0.0)
    surface("rust_metal", 2, blotch=0.3, runs=0.2, metal=0.15)
    surface("painted_metal", 2, blotch=0.12, runs=0.18, shine=0.45)
    surface("wood_boards", 1.96, blotch=0.35, runs=0.2)
    surface("cloth", 2, blotch=0.15, runs=0.08, shine=0.2)
    surface("canvas", 1.4, albedo="cloth", relief="cloth", blotch=0.06, runs=0.12, shine=0.15, depth=0.5)
    surface("glass_dark", 2, blotch=0.0, runs=0.0, shine=0.7)
    surface("rubble", 3, blotch=0.3, runs=0.0)
    surface("bark", 1, blotch=0.3, runs=0.0)
    material("asphalt", "asphalt", {
        "albedo_tex": "asphalt_a", "normal_tex": "asphalt_n", "orm_tex": "asphalt_orm",
        "detail_tex": "road_detail", "grime_tex": "grime"})
    material("dirt", "dirt", {
        "albedo_tex": "dirt_a", "normal_tex": "dirt_n", "orm_tex": "dirt_orm", "grime_tex": "grime"})
    material("foliage", "foliage", {"albedo_tex": "foliage_a", "grime_tex": "grime"})
    material("grass", "grass", {})
    material("bulb", "bulb", {})
    surface("chimney_brick", 4, albedo="brick_red", relief="brick", crack="chimney_cracks", tint=(216, 204, 200), blotch=0.75, runs=0.35,
            anchored="false", sooty=1.0)
    surface("strata", 7, tint=(240, 232, 228), blotch=0.3, runs=0.12, shine=0.25)
    surface("boulder", 3, tint=(240, 232, 228), blotch=0.22, runs=0.0, shine=0.25, anchored="false")
    surface("rubber", 1, blotch=0.2, runs=0.0, shine=0.3)
    material("pit_ground", "pit_ground", {
        "albedo_tex": "sand_a", "normal_tex": "sand_n", "orm_tex": "sand_orm", "grime_tex": "grime",
        "rock_tex": "boulder_a", "rock_normal_tex": "boulder_n"}, tint=(240, 236, 232))
    material("pit_road", "pit_road", {
        "albedo_tex": "sand_a", "normal_tex": "sand_n", "orm_tex": "sand_orm", "grime_tex": "grime",
        "haul_tex": "haul_a", "haul_normal_tex": "haul_n", "haul_orm_tex": "haul_orm"}, tint=(240, 236, 232))
    material("tumble", "tumble", {"albedo_tex": "brick_red_a", "normal_tex": "brick_n", "orm_tex": "brick_orm"})
    # Breaker's Beach: old ship's paint flaking off rust. Some of it moves, so none is anchored.
    ship = dict(albedo="rust_metal", relief="rust_metal", blotch=0.4, runs=0.55, metal=0.1, anchored="false",
                dirt_colour=(92, 48, 28))
    surface("ship_black", 2, coat=(0.62, (52, 54, 58)), **ship)
    surface("ship_red", 2, coat=(0.5, (190, 74, 42)), **ship)
    surface("ship_white", 2, coat=(0.69, (236, 232, 220)), **ship)
    surface("ship_deck", 2, coat=(0.5, (104, 138, 128)), **ship)
    surface("ship_rust", 2, tint=(255, 214, 190), **ship)
    material("sand", "sand", {"albedo_tex": "beach_sand_a", "normal_tex": "beach_sand_n", "orm_tex": "beach_sand_orm", "grime_tex": "grime"})
    material("sand_road", "sand_road", {
        "albedo_tex": "beach_sand_a", "normal_tex": "beach_sand_n", "orm_tex": "beach_sand_orm", "grime_tex": "grime"})
    material("sea", "sea", {"normal_tex": "water_n", "grime_tex": "grime"})
    material("snow", "snow", {"normal_tex": "snow_n", "data_tex": "snow_d", "grime_tex": "grime"})
    material("spruce", "spruce", {"albedo_tex": "spruce_a"})
    material("window_lit", "window_lit", {"grime_tex": "grime"})
    surface("icicle", 2, albedo="cloth", relief="glass_dark", blotch=0.0, runs=0.0, shine=0.9, tint=(255, 255, 255))
