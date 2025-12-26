"""Prepare the three GLBs of strokes.mjs for editing in Blender, plus a separate hero variant.
Launch a fresh Blender process with --background --factory-startup --python-exit-code 1 --python.
No packages or external files beyond the supplied models are needed.
"""
import sys
from pathlib import Path
from math import radians
from datetime import datetime

import bpy

HERE = Path(__file__).resolve().parent
INPUT = HERE.parent / "game" / "glyph" / "models"
KEYS = ("bow", "draw", "maw")


def select_only(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def relink(obj, col):
    col.objects.link(obj)
    for other in list(obj.users_collection):
        if other != col:
            other.objects.unlink(obj)


def load_piece(key):
    col = bpy.data.collections.new("Glyph_" + key)
    bpy.context.scene.collection.children.link(col)
    existing = set(bpy.data.objects)
    result = bpy.ops.import_scene.gltf(filepath=str(INPUT / (key + ".glb")))
    if "FINISHED" not in result:
        raise RuntimeError("Could not import " + key)
    objs = [o for o in bpy.data.objects if o not in existing]
    if not any(o.type == "MESH" for o in objs):
        raise RuntimeError("Missing mesh for " + key)
    root = bpy.data.objects.new("Rig_" + key, None)
    col.objects.link(root)
    root.empty_display_size = 0.32
    for obj in objs:
        relink(obj, col)
        if not obj.parent:
            obj.parent = root
        obj.name = key + "_" + obj.name
    return col, root


def alloy(name, rgb, metal, rough):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    pbr = material.node_tree.nodes.get("Principled BSDF")
    if pbr is None:
        pbr = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    pbr.inputs["Base Color"].default_value = (*rgb, 1.0)
    pbr.inputs["Metallic"].default_value = metal
    pbr.inputs["Roughness"].default_value = rough
    material.diffuse_color = (*rgb, 1.0)
    return material


def trim(col, parent, name, pos, size, material, radius, tilt=0.0):
    # Blender uses Z up, and the front of the GLB faces Blender -Y.
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.context.view_layer.update()
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.y = radians(tilt)
    obj.parent = parent
    obj.data.materials.append(material)
    bevel = obj.modifiers.new("Edge radius", "BEVEL")
    bevel.width = radius
    bevel.segments = 3
    bevel.limit_method = "ANGLE"
    relink(obj, col)


def detail_draw(col, root):
    steel = alloy("Rail gunmetal", (0.055, 0.085, 0.13), 0.83, 0.29)
    bronze = alloy("Rail bronze", (0.65, 0.27, 0.045), 0.77, 0.23)
    silver = alloy("Brushed steel", (0.54, 0.63, 0.68), 0.78, 0.30)
    # Secondary side armour and fins leave the main vertical stroke visible.
    for sign in (-1, 1):
        trim(col, root, "Guide shoe", (1.884, -0.01, sign * 0.896),
             (0.138, 0.41, 0.86), steel, 0.032)
        trim(col, root, "Guide brass", (1.905, -0.232, sign * 0.896),
             (0.084, 0.064, 0.64), bronze, 0.015)
        trim(col, root, "Housing cheek", (1.63 + sign * 0.297, -0.30, 0),
             (0.123, 0.21, 0.56), silver, 0.034)
        for j in range(4):
            trim(col, root, "Vent", (1.963, -0.044, sign * (0.67 + j * 0.14)),
                 (0.145, 0.37, 0.052), bronze if j == 3 else steel, 0.011, sign * 19)
        trim(col, root, "End stop", (1.63, 0.0, sign * 1.64 + 0.03),
             (0.47, 0.425, 0.128), steel, 0.028)
    trim(col, root, "Guide spine", (1.63, 0.31, 0.03), (0.17, 0.11, 3.02), bronze, 0.025)


def main():
    if not bpy.app.background or "--factory-startup" not in sys.argv or bpy.data.filepath:
        raise RuntimeError("Use a new background process with --factory-startup and no open file.")
    for key in KEYS:
        if not (INPUT / (key + ".glb")).is_file():
            raise FileNotFoundError(key + ".glb")
    out = HERE / ("build_" + datetime.now().strftime("%Y%m%d_%H%M%S_%f"))
    out.mkdir(exist_ok=False)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    items = {key: load_piece(key) for key in KEYS}
    col, root = items["draw"]
    detail_draw(col, root)
    bpy.context.view_layer.update()
    select_only(list(col.objects))
    result = bpy.ops.export_scene.gltf(
        filepath=str(out / "draw_detail.glb"), export_format="GLB",
        use_selection=True, export_apply=True)
    if "FINISHED" not in result or not (out / "draw_detail.glb").is_file():
        raise RuntimeError("Failed to export draw_detail.glb")
    # Spread the characters only after exporting the in-game asset at its origin.
    for key, x in zip(KEYS, (-4.3, -0.3, 4.3)):
        items[key][1].location.x = x
    select_only([root])
    bpy.context.view_layer.update()
    result = bpy.ops.wm.save_as_mainfile(filepath=str(out / "glyphs.blend"))
    if "FINISHED" not in result:
        raise RuntimeError("Failed to save .blend")
    print("Prepared", out)


if __name__ == "__main__":
    main()
