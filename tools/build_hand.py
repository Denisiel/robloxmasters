# Модель белой мультяшной руки в двух позах. Запуск:
# "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/build_hand.py
#
# Оси модели как у руки в игре: X вправо, Y вдоль пальцев, -Z сторона ладони (к поверхности).
# Правая рука: большой палец со стороны -X.

import math
import os

import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hand")

SCALE = 0.8
VOXEL_SIZE = 0.016
SMOOTH_FACTOR = 0.5
SMOOTH_REPEAT = 12
TARGET_TRIS = 5000

FINGER_RADIUS = 0.158
FINGER_TIP_RADIUS = 0.15
# x основания, y основания, длины фаланг, разворот веером в градусах
FINGERS = [
    (-0.50, 0.52, (0.33, 0.27, 0.22), -5.0),
    (-0.167, 0.56, (0.36, 0.29, 0.24), -1.5),
    (0.167, 0.54, (0.34, 0.28, 0.23), 1.5),
    (0.50, 0.48, (0.28, 0.23, 0.19), 5.0),
]

POSES = {
    "Relaxed": {
        "curl": (10.0, 18.0, 14.0),
        "thumb": [(-0.52, -0.18, -0.08), (-0.90, 0.10, -0.20), (-1.06, 0.40, -0.30), (-1.10, 0.62, -0.34)],
    },
    # Пальцы обхватывают край или перекладину со стороны ладони, большой палец идёт им навстречу.
    "Grip": {
        "curl": (30.0, 45.0, 30.0),
        "thumb": [(-0.50, -0.15, -0.14), (-0.64, -0.18, -0.50), (-0.40, -0.12, -0.85), (-0.12, 0.12, -1.02)],
    },
}

GRIP_BAR_RADIUS = 0.27
GRIP_BAR_CENTER = Vector((0.0, 0.36, -0.57))


def add_sphere(bm, center, radius):
    matrix = Matrix.Translation(center)
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=radius, matrix=matrix)


def add_chain(bm, points, radius_start, radius_end):
    """Цепочка плотно идущих сфер: после переcборки вокселями это гладкая капсула."""
    lengths = [(points[i + 1] - points[i]).length for i in range(len(points) - 1)]
    total = sum(lengths)
    walked = 0.0
    for index, length in enumerate(lengths):
        steps = max(int(length / (min(radius_start, radius_end) * 0.25)), 1)
        for step in range(steps + 1):
            t = step / steps
            position = points[index].lerp(points[index + 1], t)
            fraction = (walked + length * t) / total
            add_sphere(bm, position, radius_start + (radius_end - radius_start) * fraction)
        walked += length


def add_palm(bm):
    half = Vector((0.72, 0.64, 0.27))
    before = set(bm.verts)
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=1.0)
    for vert in set(bm.verts) - before:
        co = vert.co
        rounded = [math.copysign(abs(value) ** 0.68, value) for value in co]
        vert.co = Vector((rounded[0] * half.x, rounded[1] * half.y, rounded[2] * half.z))
    # Подушка у основания большого пальца и запястье.
    add_sphere(bm, Vector((-0.36, -0.22, -0.12)), 0.29)
    add_sphere(bm, Vector((0.34, -0.30, -0.08)), 0.24)
    # Три капсулы рядом дают широкое плоское запястье без бугра над ладонью и без ложбинок.
    for x in (-0.22, -0.11, 0.0, 0.11, 0.22):
        add_chain(bm, [Vector((x, -0.4, 0.0)), Vector((x * 0.92, -0.9, 0.0))], 0.25, 0.235)


def add_finger(bm, finger, curl):
    x, y, phalanges, spread = finger
    position = Vector((x, y - 0.12, 0.0))
    points = [position.copy()]
    angle = 0.0
    tilt = math.radians(spread)
    for length, bend in zip(phalanges, curl):
        angle += math.radians(bend)
        direction = Vector(
            (math.sin(tilt) * math.cos(angle), math.cos(tilt) * math.cos(angle), -math.sin(angle))
        )
        position = position + direction * length
        points.append(position.copy())
    points[0].y += 0.0
    add_chain(bm, points, FINGER_RADIUS, FINGER_TIP_RADIUS)


def apply_modifier(obj, name):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=name)


def build_hand(pose_name):
    pose = POSES[pose_name]
    bm = bmesh.new()
    add_palm(bm)
    for finger in FINGERS:
        add_finger(bm, finger, pose["curl"])
    add_chain(bm, [Vector(p) for p in pose["thumb"]], 0.23, 0.17)

    # В Blender вверх идёт Z: при экспорте с осями Y и -Z получатся исходные оси модели.
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"))
    bmesh.ops.scale(bm, vec=(SCALE, SCALE, SCALE), verts=bm.verts)

    mesh = bpy.data.meshes.new(f"Hand_{pose_name}")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"Hand_{pose_name}", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = VOXEL_SIZE * SCALE
    remesh.use_smooth_shade = True
    apply_modifier(obj, remesh.name)

    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = SMOOTH_FACTOR
    smooth.iterations = SMOOTH_REPEAT
    apply_modifier(obj, smooth.name)

    triangles = sum(len(polygon.vertices) - 2 for polygon in obj.data.polygons)
    if triangles > TARGET_TRIS:
        decimate = obj.modifiers.new("Decimate", "DECIMATE")
        decimate.ratio = TARGET_TRIS / triangles
        apply_modifier(obj, decimate.name)

    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    obj.select_set(False)
    return obj


def white_material():
    material = bpy.data.materials.new("HandWhite")
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (0.95, 0.95, 0.95, 1.0)
    principled.inputs["Roughness"].default_value = 0.55
    return material


def export_fbx(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT_DIR, f"{obj.name}.fbx"),
        use_selection=True,
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_ALL",
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        bake_anim=False,
    )
    obj.select_set(False)


def add_preview_bar():
    center = (GRIP_BAR_CENTER.x, -GRIP_BAR_CENTER.z, GRIP_BAR_CENTER.y)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=48,
        radius=GRIP_BAR_RADIUS * SCALE,
        depth=3.0,
        location=tuple(value * SCALE for value in center),
        rotation=(0.0, math.radians(90), 0.0),
    )
    bar = bpy.context.active_object
    bar.name = "PreviewBar_notExported"
    for polygon in bar.data.polygons:
        polygon.use_smooth = True
    material = bpy.data.materials.new("PreviewBar")
    material.use_nodes = True
    material.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (0.08, 0.08, 0.1, 1.0)
    bar.data.materials.append(material)
    return bar


def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.render.resolution_x = 800
    scene.render.resolution_y = 800
    scene.render.image_settings.file_format = "PNG"
    world = bpy.data.worlds.new("Preview")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.19, 0.24, 1.0)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    scene.world = world
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 2.2
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(60), 0.0, math.radians(35))
    bpy.context.collection.objects.link(sun)
    camera_data = bpy.data.cameras.new("Camera")
    camera_data.lens = 110
    camera = bpy.data.objects.new("Camera", camera_data)
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    return camera


def render(camera, location, target, path):
    camera.location = location
    direction = Vector(target) - Vector(location)
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    material = white_material()
    hands = {}
    for name in POSES:
        obj = build_hand(name)
        obj.data.materials.append(material)
        hands[name] = obj
        triangles = sum(len(polygon.vertices) - 2 for polygon in obj.data.polygons)
        size = obj.dimensions
        print(f"[hand] {obj.name}: треугольников {triangles}, размер {size.x:.2f} x {size.y:.2f} x {size.z:.2f}")
        export_fbx(obj)

    bar = add_preview_bar()
    bar.hide_render = True
    bar.hide_viewport = True
    bar.hide_set(True)
    camera = setup_render()

    center = (0.0, 0.0, 0.3)
    views = {
        "back": (2.6, -8.5, 2.2),
        "front": (-3.2, 8.2, 2.0),
        "side": (7.6, 4.2, 1.6),
    }
    for name, obj in hands.items():
        for other_name, other in hands.items():
            other.hide_render = other_name != name
        bar.hide_render = name != "Grip"
        for view, location in views.items():
            render(camera, location, center, os.path.join(OUT_DIR, f"preview_{name}_{view}.png"))

    # В файле видна поза Relaxed, а Grip лежит рядом.
    hands["Grip"].location.x = 3.0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "hand.blend"))
    print("[hand] готово:", OUT_DIR)


main()
