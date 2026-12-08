# Экспорт белой руки для Roblox: облегчает копию сетки из hand_white.blend и пишет FBX.
# Сам .blend не меняется. Запуск:
# "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background assets/models/hand_white/hand_white.blend --python tools/export_hand_white.py
#
# Оси FBX как у руки в игре: X вправо, Y вдоль пальцев, -Z сторона ладони (к поверхности).

import math
import os

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hand_white")
FBX_PATH = os.path.join(OUT_DIR, "Hand_White.fbx")

TARGET_TRIS = 10000
SMOOTH_FACTOR = 0.5
SMOOTH_REPEAT = 1
PREVIEW_SIZE = 800
PREVIEW_SAMPLES = 32
# Камера смотрит на руку как в hand_final.png: сторона ладони видна на втором кадре.
PREVIEW_VIEWS = {"back": (35.0, 15.0), "palm": (215.0, 15.0)}
PREVIEW_DISTANCE = 14.0
PREVIEW_TARGET = Vector((-0.2, 0.0, 2.2))


def triangles(obj):
    return sum(len(polygon.vertices) - 2 for polygon in obj.data.polygons)


def game_bounds(obj):
    """Габариты в осях игры: x как есть, y из Z Blender, z из минус Y Blender."""
    points = [obj.matrix_world @ vert.co for vert in obj.data.vertices]
    game = [(p.x, p.z, -p.y) for p in points]
    return [(min(g[i] for g in game), max(g[i] for g in game)) for i in range(3)]


def decimated_copy(source):
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = "Hand_White"
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = TARGET_TRIS / triangles(obj)
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    # Прореживание оставляет мелкую рябь, в Roblox она заметна при близкой камере.
    smooth = obj.modifiers.new("SmoothFinish", "SMOOTH")
    smooth.factor = SMOOTH_FACTOR
    smooth.iterations = SMOOTH_REPEAT
    bpy.ops.object.modifier_apply(modifier=smooth.name)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    obj.data.update()
    return obj


def export_fbx(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=FBX_PATH,
        use_selection=True,
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_ALL",
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        bake_anim=False,
    )
    obj.select_set(False)


def render_previews(light_obj, heavy_obj):
    scene = bpy.context.scene
    scene.render.resolution_x = PREVIEW_SIZE
    scene.render.resolution_y = PREVIEW_SIZE
    scene.cycles.samples = PREVIEW_SAMPLES
    camera_data = bpy.data.cameras.new("Preview")
    camera_data.lens = 90
    camera = bpy.data.objects.new("Preview", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    key = next((item for item in scene.objects if item.type == "LIGHT"), None)
    for label, obj, other in (("full", heavy_obj, light_obj), ("light", light_obj, heavy_obj)):
        obj.hide_render = False
        other.hide_render = True
        for view, (azimuth, elevation) in PREVIEW_VIEWS.items():
            a = math.radians(azimuth)
            e = math.radians(elevation)
            offset = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * PREVIEW_DISTANCE
            camera.location = PREVIEW_TARGET + offset
            camera.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()
            if key:
                key.rotation_euler = camera.rotation_euler
            scene.render.filepath = os.path.join(OUT_DIR, f"export_{label}_{view}.png")
            bpy.ops.render.render(write_still=True)


def main():
    source = bpy.data.objects["Hand"]
    print(f"[export] исходная: треугольников {triangles(source)}, сдвиг {tuple(source.location)}")
    light = decimated_copy(source)
    print(f"[export] облегчённая: треугольников {triangles(light)}")
    bounds = game_bounds(light)
    center = [(low + high) / 2 for low, high in bounds]
    print(f"[export] границы в осях игры: {[(round(a, 3), round(b, 3)) for a, b in bounds]}")
    print(f"[export] центр в осях игры: {[round(value, 3) for value in center]}")
    export_fbx(light)
    render_previews(light, source)
    print("[export] готово:", FBX_PATH)


main()
