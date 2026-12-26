"""Validate five local GLBs, then build an isolated Blender artist scene.

    python3 blender/prepare_chess.py --check
    python3 blender/prepare_chess.py

The launcher never installs software. Set BLENDER_BIN for a custom executable.
Direct Blender usage is documented in CHESS.md.
"""
import json
import math
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
MODELS = HERE.parent / 'game' / 'glyph' / 'models'
# File, Outliner label, plinth label, floor position, indicator colour.
LINEUP = (
    ('chariot', '車 · 冰青激光', 'CHARIOT   /   LASER', (-5.79, 0, 0), (.009, .64, 1.0)),
    ('horse', '馬 · 金橙连射', 'HORSE   /   VOLLEY', (0, 0, 0), (1.0, .33, .021)),
    ('cannon', '炮 · 朱红聚能', 'CANNON   /   BURST', (5.79, 0, 0), (1.0, .085, .015)),
    ('husk', '尸 · 追兵', 'HUSK   /   PURSUIT', (-3.03, 3.8, 4.61), (.95, .041, .009)),
    ('reaper', '死 · 重装', 'REAPER   /   HEAVY', (3.03, 3.8, 4.61), (1.0, .042, .012)),
)
PARTS = {'Iris', 'FinL', 'FinR', 'RailL', 'RailR', 'Armor'}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_models():
    """Validate the generator's specific packed format, including every index."""
    for index, (key, *_rest) in enumerate(LINEUP):
        raw = (MODELS / (key + '.glb')).read_bytes()
        magic, version, length, jsize, chunk = struct.unpack_from('<4sIII4s', raw)
        require((magic, version, length, chunk) == (b'glTF', 2, len(raw), b'JSON'), key)
        doc = json.loads(raw[20:20+jsize])
        size, tag = struct.unpack_from('<I4s', raw, 20+jsize)
        binary = raw[28+jsize:]
        require(tag == b'BIN\0' and size == len(binary), key + ' bad binary chunk')
        require(doc['buffers'] == [{'byteLength': size}], key + ' unexpected external buffer')
        parts = {node['name'] for node in doc['nodes'] if 'mesh' in node}
        require(parts == (PARTS if index < 3 else {'Armor'}), key + ' missing pivots')
        require(len(parts) == len(doc['meshes']), key + ' missing geometry')

        def values(accessor_id, fmt):
            attr = doc['accessors'][accessor_id]
            view = doc['bufferViews'][attr['bufferView']]
            start = view['byteOffset']
            end = start + view['byteLength']
            require(0 <= start < end <= size and start % 4 == 0, key + ' invalid bounds')
            require(end-start == attr['count'] * struct.calcsize(fmt), key + ' bad stride')
            return struct.iter_unpack(fmt, binary[start:end])

        triangles = 0
        for mesh in doc['meshes']:
            for prim in mesh['primitives']:
                require(0 <= prim['material'] < len(doc['materials']), key + ' missing material')
                attrs = prim['attributes']
                points = list(values(attrs['POSITION'], '<fff'))
                normals = list(values(attrs['NORMAL'], '<fff'))
                indices = list(values(prim['indices'], '<H'))
                require(len(points) == len(normals) > 0, key + ' mismatched normals')
                require(all(math.isfinite(v) for p in points for v in p), key + ' invalid position')
                require(all(abs(math.hypot(*n)-1) < 1e-5 for n in normals), key + ' invalid normal')
                require(len(indices) % 3 == 0 and max(indices)[0] < len(points), key + ' bad triangle')
                triangles += len(indices)//3
        print(f'{key}: {len(parts)} assemblies, {triangles} triangles', flush=True)


def launcher():
    check_models()
    if '--check' in sys.argv:
        return
    exe = os.environ.get('BLENDER_BIN') or shutil.which('blender')
    if not exe:
        options = [Path('/Applications/Blender.app/Contents/MacOS/Blender')]
        if sys.platform == 'win32':
            base = Path(os.environ.get('ProgramFiles', 'C:/Program Files')) / 'Blender Foundation'
            options += sorted(base.glob('Blender */blender.exe'), reverse=True)
        exe = next((str(p) for p in options if p.is_file()), None)
    if not exe:
        raise SystemExit('GLBs validated. Blender not found. Set BLENDER_BIN to the executable.')
    subprocess.run([exe, '--background', '--factory-startup', '--disable-autoexec',
                    '--python-exit-code', '1', '--python', str(Path(__file__).resolve()),
                    '--', '--build-chess'], check=True)


def move_to(obj, collection):
    if collection not in obj.users_collection:
        collection.objects.link(obj)
    for previous in tuple(obj.users_collection):
        if previous != collection:
            previous.objects.unlink(obj)


def shader(name, rgb, metallic=.0, emission=.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1.0)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (*rgb, 1.0)
    bsdf.inputs['Metallic'].default_value = metallic
    bsdf.inputs['Roughness'].default_value = .326
    if emission:
        # Principled BSDF changed the emission socket name in Blender 4.
        socket = bsdf.inputs.get('Emission Color')
        if socket is None:
            socket = bsdf.inputs['Emission']
        socket.default_value = (*rgb, 1.0)
        bsdf.inputs['Emission Strength'].default_value = emission
    return mat


def rig(collection, key, pos):
    old = set(bpy.data.objects)
    result = bpy.ops.import_scene.gltf(filepath=str(MODELS / (key + '.glb')), merge_vertices=True)
    require('FINISHED' in result, 'Failed to import ' + key)
    imported = [o for o in bpy.data.objects if o not in old]
    require(any(o.type == 'MESH' for o in imported), 'No meshes in ' + key)
    holder = bpy.data.objects.new(collection.name, None)
    collection.objects.link(holder)
    holder.empty_display_type = 'PLAIN_AXES'
    holder.empty_display_size = .35
    holder['source_glb'] = key + '.glb'
    for obj in imported:
        move_to(obj, collection)
        if obj.parent is None:
            obj.parent = holder
        # Preserve original pivot IDs even when Blender appends a numeric suffix.
        obj['glyph_pivot'] = obj.name.split('.')[0]
        for slot in obj.material_slots:
            mat = slot.material
            if mat and not mat.name.startswith(key + ' / '):
                mat.name = key + ' / ' + mat.name.split('.')[0]
    bpy.context.view_layer.update()
    bottom = min((o.matrix_world @ Vector(corner)).z for o in imported
                 if o.type == 'MESH' for corner in o.bound_box)
    holder.location = Vector(pos) + Vector((0, 0, .19 - bottom))
    return holder


def stand(collection, origin, label, accent, metal, edge):
    x, y, z = origin
    for i, (height, radius, mat) in enumerate(((0, 2.53, metal), (.123, 2.48, accent),
                                               (.159, 2.40, edge))):
        bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=radius,
            depth=(.22,.035,.046)[i], location=(x,y,z+height))
        obj = bpy.context.object
        obj.name = label + ' / Deck ' + str(i)
        move_to(obj, collection)
        obj.data.materials.append(mat)
        mod = obj.modifiers.new('Machined lip', 'BEVEL')
        mod.width, mod.segments = (.027 if i == 0 else .007), 3
    lettering = bpy.data.curves.new(label, 'FONT')
    lettering.body = label
    lettering.align_x, lettering.align_y = 'CENTER', 'CENTER'
    lettering.size, lettering.extrude = .216, .004
    lettering.materials.append(accent)
    plate = bpy.data.objects.new(label, lettering)
    collection.objects.link(plate)
    plate.rotation_euler.x = math.radians(70)
    plate.location = (x, y-2.53, z-.047)


def aim(obj, location, target):
    obj.location = location
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat('-Z', 'Y').to_euler()


def studio(scene, collection):
    target = (0, 1.9, 4.57)
    for name, pos, power, size, tint in (
            ('Key / porcelain', (-6,-7,12), 2130, 8, (1.0,.93,.79)),
            ('Fill / sky', (8,-5,8), 1410, 7, (.66,.84,1.0)),
            ('Rim / blue', (0,6,12), 2900, 9, (.55,.78,1.0))):
        light = bpy.data.lights.new(name, 'AREA')
        light.energy, light.size, light.color = power, size, tint
        obj = bpy.data.objects.new(name, light)
        collection.objects.link(obj)
        aim(obj, pos, target)
    cam = bpy.data.cameras.new('阵列 · 全景')
    cam.type, cam.ortho_scale = 'ORTHO', 18.6
    scene.camera = bpy.data.objects.new('阵列 · 全景', cam)
    collection.objects.link(scene.camera)
    aim(scene.camera, (0,-27,10.4), target)
    scene.render.resolution_x, scene.render.resolution_y = 2400, 1500
    scene.render.resolution_percentage = 100
    world = bpy.data.worlds.new('蓝黑棚景')
    world.use_nodes = True
    bg = next(node for node in world.node_tree.nodes if node.type == 'BACKGROUND')
    bg.inputs[0].default_value = (.016,.024,.042,1)
    scene.world = world


def build():
    require(bpy.app.background and '--factory-startup' in sys.argv and not bpy.data.filepath
            and not bpy.data.is_dirty, 'Use a fresh background Blender process with factory defaults.')
    check_models()
    # This is the isolated, unsaved factory startup process only.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = '汉字机甲 · 車馬炮'
    def group(name):
        col = bpy.data.collections.new(name)
        scene.collection.children.link(col)
        return col
    display = group('90 · 名牌与底座')
    light_rig = group('91 · 棚灯与相机')
    metal = shader('Deck / Blackened metal', (.023,.032,.049), .68)
    edge = shader('Deck / Brushed steel', (.081,.115,.147), .71)
    roots = []
    for index, (key, title, label, pos, color) in enumerate(LINEUP, start=1):
        roots.append(rig(group(f'{index:02} · {title}'), key, pos))
        accent = shader(key + ' / Label', color, .16, 1.2)
        stand(display, pos, f'{index:02}   {label}', accent, metal, edge)
    studio(scene, light_rig)
    bpy.ops.object.select_all(action='DESELECT')
    roots[0].select_set(True)
    bpy.context.view_layer.objects.active = roots[0]
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                space = area.spaces.active
                space.region_3d.view_perspective = 'CAMERA'
                space.shading.color_type = 'MATERIAL'
                space.overlay.show_overlays = False
    dest = Path(tempfile.mkdtemp(prefix='build_chess_', dir=HERE)) / 'chess_studio.blend'
    result = bpy.ops.wm.save_as_mainfile(filepath=str(dest))
    require('FINISHED' in result and dest.is_file(), 'Failed to save the model library')
    print('Saved', dest)


if __name__ == '__main__':
    if '--build-chess' in sys.argv:
        import bpy
        from mathutils import Vector
        build()
    else:
        launcher()
