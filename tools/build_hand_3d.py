# Полная 3D-кисть в стиле референса: виден каждый ракурс, поза задаётся данными.
# Запуск:
# "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/build_hand_3d.py
#
# Оси кисти: X поперёк ладони (большой палец со стороны -X), Y вдоль пальцев, +Z тыльная сторона.
# В мире к камере идёт -Y, вверх +Z. Первый столбец листа сверки это кусок референса.

import math
import os

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hand_3d")
REFERENCE = os.path.join(ROOT, "assets", "models", "hand_sheet", "reference.webp")

COLOR_CREAM = (0.98, 0.84, 0.66)
COLOR_PINK = (0.96, 0.56, 0.48)
TOON_LIGHT = (-0.55, -0.62, 0.56)
TOON_THRESHOLD = 0.14
TOON_NORMAL_WEIGHT = 0.28
TOON_POSITION_WEIGHT = 0.62
LIGHT_TOP = (-0.2, -0.45, -0.85)  # розовая тыльная сторона сверху, как на референсе

FLAT_SHARE = 0.68
VOXEL = 0.022
PALM_SMOOTH = 8
TILE = 520
LINE = 12.5
LINE_MIN_STROKE = 30.0
SAMPLES = 24
VIEW_SIZE = 3.9
POSE_SPACING = 4.5
HULL_THICKNESS = 0.035

FINGERS = (
    ("Index", -0.50, 0.46, (0.42, 0.32, 0.26), -5.0),
    ("Middle", -0.167, 0.50, (0.44, 0.34, 0.28), -1.5),
    ("Ring", 0.167, 0.48, (0.42, 0.32, 0.26), 1.5),
    ("Pinky", 0.50, 0.42, (0.36, 0.28, 0.24), 5.0),
)
# Сомкнутые пальцы приплюснуты и касаются соседей: так между ними идёт сплошная линия.
WIDTH_CLOSED = 0.163
DEPTH_CLOSED = 0.27
RADIUS_FREE = 0.30
JOINT_BULGE = 0.07

CURL = (90.0, 92.0, 70.0)
STRAIGHT = (2.0, 4.0, 3.0)
SOFT = (12.0, 18.0, 14.0)
CLAW = (30.0, 46.0, 30.0)

THUMB_ACROSS = [(-0.56, -0.34, -0.20), (-0.76, -0.30, -0.48), (-0.52, -0.28, -0.68), (-0.28, -0.28, -0.72)]
THUMB_ACROSS_SCALE = 0.78
THUMB_UP = [(-0.46, -0.18, -0.18), (-0.78, -0.08, -0.24), (-1.06, -0.04, -0.26), (-1.30, -0.02, -0.24)]
THUMB_OPEN = [(-0.50, -0.26, -0.10), (-0.90, -0.02, -0.18), (-1.18, 0.32, -0.24), (-1.28, 0.64, -0.26)]
THUMB_ALONG = [(-0.48, -0.20, -0.14), (-0.76, 0.08, -0.22), (-0.84, 0.40, -0.26), (-0.84, 0.70, -0.28)]

# Поза: сгибы пальцев, сомкнуты ли (иначе свободно), наклон пальцев, большой палец,
# ракурс как на референсе (spin, tilt, roll), рамка на референсе (x0, y0, x1, y1).
POSES = {
    "ThumbUp": {
        "curl": (CURL, CURL, CURL, CURL),
        "closed": (True, True, True, True),
        "thumb": THUMB_UP,
        "hero": (180, 0, -90),
        "box": (10, 15, 90, 145),
    },
    "Fist": {
        "curl": (CURL, CURL, CURL, CURL),
        "closed": (True, True, True, True),
        "thumb": THUMB_ACROSS,
        "hero": (180, 0, -90),
        "box": (30, 280, 115, 365),
    },
    "Point": {
        "curl": (STRAIGHT, CURL, CURL, CURL),
        "closed": (False, True, True, True),
        "thumb": THUMB_ACROSS,
        "hero": (180, 0, 0),
        "box": (470, 5, 570, 145),
    },
    "Peace": {
        "curl": (STRAIGHT, STRAIGHT, CURL, CURL),
        "closed": (False, False, True, True),
        "fan": (-15.0, 13.0, None, None),
        "thumb": THUMB_ACROSS,
        "hero": (180, 0, 0),
        "box": (245, 15, 345, 140),
    },
    "Open": {
        "curl": (SOFT, SOFT, SOFT, SOFT),
        "closed": (False, False, False, False),
        "fan": (-30.0, -8.0, 12.0, 34.0),
        "radius": 0.21,
        "thumb": THUMB_OPEN,
        "light": (0.75, -0.55, -0.35),
        "hero": (180, 0, -18),
        "box": (245, 695, 345, 825),
    },
    "Claw": {
        "curl": (CLAW, CLAW, CLAW, CLAW),
        "closed": (False, False, False, False),
        "fan": (-20.0, -7.0, 7.0, 20.0),
        "thumb": THUMB_ALONG,
        "light": LIGHT_TOP,
        "radius": 0.22,
        "hero": (0, 52, 178),
        "box": (10, 720, 125, 810),
    },
}
ORBIT = (0.0, 90.0, 180.0, 270.0)


def add_blob(bm, center, half, power=0.7):
    before = set(bm.verts)
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1.0)
    for vert in set(bm.verts) - before:
        co = vert.co
        vert.co = Vector(
            (
                center[0] + math.copysign(abs(co.x) ** power, co.x) * half[0],
                center[1] + math.copysign(abs(co.y) ** power, co.y) * half[1],
                center[2] + math.copysign(abs(co.z) ** power, co.z) * half[2],
            )
        )


def add_ball(bm, center, radius):
    add_blob(bm, center, (radius, radius, radius), power=1.0)


def spline(points, steps=7):
    points = [Vector(p) for p in points]
    extended = [points[0] * 2 - points[1]] + points + [points[-1] * 2 - points[-2]]
    result = []
    for i in range(1, len(extended) - 2):
        p0, p1, p2, p3 = extended[i - 1 : i + 3]
        for step in range(steps):
            t = step / steps
            result.append(
                0.5
                * (
                    2 * p1
                    + (p2 - p0) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                    + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t
                )
            )
    result.append(points[-1].copy())
    return result


def add_tube(bm, points, profile, width_ratio=1.0, sides=20):
    """Замкнутая труба. profile(t) даёт радиус; width_ratio сжимает сечение по оси X кисти."""
    path = spline(points)
    count = len(path)
    tangents = []
    for i in range(count):
        tangents.append((path[min(i + 1, count - 1)] - path[max(i - 1, 0)]).normalized())
    across = Vector((1.0, 0.0, 0.0))
    side = None

    stations = []
    cap = 6
    start_radius = profile(0.0)
    end_radius = profile(1.0)
    for i in range(cap):
        angle = (math.pi / 2) * i / cap
        stations.append((path[0] - tangents[0] * start_radius * math.cos(angle), start_radius * math.sin(angle), 0))
    for i in range(count):
        stations.append((path[i], profile(i / (count - 1)), i))
    for i in range(1, cap + 1):
        angle = (math.pi / 2) * i / cap
        stations.append(
            (path[-1] + tangents[-1] * end_radius * math.sin(angle), end_radius * math.cos(angle), count - 1)
        )

    rings = []
    for position, radius, index in stations:
        tangent = tangents[index]
        if width_ratio < 1.0:
            side = (across - tangent * across.dot(tangent)).normalized()
        else:
            base = side if side is not None else tangent.orthogonal()
            side = (base - tangent * base.dot(tangent)).normalized()
        other = tangent.cross(side)
        radius = max(radius, 0.001)
        rings.append(
            [
                bm.verts.new(
                    position
                    + side * (radius * width_ratio * math.cos(2 * math.pi * s / sides))
                    + other * (radius * math.sin(2 * math.pi * s / sides))
                )
                for s in range(sides)
            ]
        )
    for a, b in zip(rings, rings[1:]):
        for s in range(sides):
            bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s]))


def finger_profile(radius, lengths):
    """Радиус с утолщениями на суставах и чуть тоньше к кончику."""
    total = sum(lengths)
    joints = (lengths[0] / total, (lengths[0] + lengths[1]) / total)

    def profile(t):
        bulge = sum(math.exp(-(((t - joint) / 0.11) ** 2)) for joint in joints)
        return radius * (1.0 - 0.08 * t + JOINT_BULGE * bulge)

    return profile


def finger_points(base_x, base_y, lengths, curl, spread):
    position = Vector((base_x, base_y - 0.1, 0.03))
    points = [position.copy()]
    angle = 0.0
    tilt = math.radians(spread)
    for length, bend in zip(lengths, curl):
        angle += math.radians(bend)
        direction = Vector((math.sin(tilt) * math.cos(angle), math.cos(tilt) * math.cos(angle), -math.sin(angle)))
        position = position + direction * length
        points.append(position.copy())
    return points


def thumb_profile(t):
    return 0.37 - 0.08 * t + 0.03 * math.sin(t * math.pi)


def make_palm():
    bm = bmesh.new()
    add_blob(bm, (0.0, -0.10, 0.0), (0.74, 0.70, 0.37), power=0.66)
    add_ball(bm, (-0.40, -0.26, -0.20), 0.36)  # подушка большого пальца
    add_ball(bm, (0.42, -0.30, -0.18), 0.27)  # подушка мизинца
    for x, y in ((-0.50, 0.46), (-0.167, 0.50), (0.167, 0.48), (0.50, 0.42)):
        add_ball(bm, (x, y, 0.10), 0.20)  # костяшки
    mesh = bpy.data.meshes.new("PalmRaw")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("PalmRaw", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = VOXEL
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = PALM_SMOOTH
    bpy.ops.object.modifier_apply(modifier=smooth.name)
    decimate = obj.modifiers.new("Decimate", "DECIMATE")
    decimate.ratio = 0.35
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    obj.select_set(False)
    return obj


def build_pose(name, data, palm, material):
    bm = bmesh.new()
    bm.from_mesh(palm.data)
    fan = data.get("fan", (None, None, None, None))
    for finger, curl, closed, lean in zip(FINGERS, data["curl"], data["closed"], fan):
        _, x, y, lengths, spread = finger
        points = finger_points(x, y, lengths, curl, spread if lean is None else lean)
        if closed:
            profile = finger_profile(DEPTH_CLOSED, lengths)
            add_tube(bm, points, profile, width_ratio=WIDTH_CLOSED / DEPTH_CLOSED)
        else:
            add_tube(bm, points, finger_profile(data.get("radius", RADIUS_FREE), lengths))
    thumb_scale = THUMB_ACROSS_SCALE if data["thumb"] is THUMB_ACROSS else 1.0
    add_tube(bm, data["thumb"], lambda t: thumb_profile(t) * thumb_scale)
    # Оси кисти в мировые: Y вверх, Z к камере.
    bmesh.ops.transform(
        bm,
        matrix=Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))),
        verts=bm.verts,
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"Hand_{name}")
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(f"Hand_{name}", mesh)
    obj.color = encode_light(data.get("light", TOON_LIGHT))
    bpy.context.collection.objects.link(obj)
    return obj


def add_viewport_hull(obj, material):
    """Контур для окна просмотра. В рендере контур рисует Freestyle."""
    mesh = obj.data.copy()
    mesh.materials.clear()
    mesh.materials.append(material)
    hull = bpy.data.objects.new(f"{obj.name}_Outline", mesh)
    bpy.context.collection.objects.link(hull)
    hull.parent = obj
    solidify = hull.modifiers.new("Hull", "SOLIDIFY")
    solidify.thickness = HULL_THICKNESS
    solidify.offset = 1.0
    solidify.use_flip_normals = True
    solidify.use_rim = False
    solidify.use_quality_normals = True
    hull.hide_render = True
    return hull


def linear(color):
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color) + (1.0,)


def skin_material():
    material = bpy.data.materials.new("HandSkin")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    principled = nodes.new("ShaderNodeBsdfPrincipled")
    principled.inputs["Roughness"].default_value = 0.5
    principled.inputs["Specular IOR Level"].default_value = 0.0
    geometry = nodes.new("ShaderNodeNewGeometry")
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    step = nodes.new("ShaderNodeMath")
    step.operation = "GREATER_THAN"
    step.inputs[1].default_value = TOON_THRESHOLD
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = linear(COLOR_PINK)
    mix.inputs["B"].default_value = linear(COLOR_CREAM)
    links.new(geometry.outputs["Normal"], dot.inputs[0])
    offset = nodes.new("ShaderNodeVectorMath")
    offset.operation = "SUBTRACT"
    place = nodes.new("ShaderNodeVectorMath")
    place.operation = "DOT_PRODUCT"
    normal_part = nodes.new("ShaderNodeMath")
    normal_part.operation = "MULTIPLY"
    normal_part.inputs[1].default_value = TOON_NORMAL_WEIGHT
    place_part = nodes.new("ShaderNodeMath")
    place_part.operation = "MULTIPLY"
    place_part.inputs[1].default_value = TOON_POSITION_WEIGHT
    total = nodes.new("ShaderNodeMath")
    total.operation = "ADD"
    links.new(geometry.outputs["Position"], offset.inputs[0])
    links.new(offset.outputs[0], place.inputs[0])
    links.new(dot.outputs["Value"], normal_part.inputs[0])
    links.new(place.outputs["Value"], place_part.inputs[0])
    links.new(normal_part.outputs[0], total.inputs[0])
    links.new(place_part.outputs[0], total.inputs[1])
    links.new(total.outputs[0], step.inputs[0])
    links.new(step.outputs[0], mix.inputs["Factor"])
    links.new(mix.outputs["Result"], principled.inputs["Base Color"])
    info = nodes.new("ShaderNodeObjectInfo")
    decode = nodes.new("ShaderNodeVectorMath")
    decode.operation = "MULTIPLY_ADD"
    decode.inputs[1].default_value = (2.0, 2.0, 2.0)
    decode.inputs[2].default_value = (-1.0, -1.0, -1.0)
    links.new(info.outputs["Color"], decode.inputs[0])
    links.new(decode.outputs[0], dot.inputs[1])
    links.new(decode.outputs[0], place.inputs[1])
    links.new(info.outputs["Location"], offset.inputs[1])
    # Основной цвет идёт свечением, чтобы совпасть с плоской заливкой референса; свет добавляет лишь объём.
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = FLAT_SHARE
    links.new(mix.outputs["Result"], emission.inputs["Color"])
    add = nodes.new("ShaderNodeAddShader")
    links.new(emission.outputs[0], add.inputs[0])
    links.new(principled.outputs[0], add.inputs[1])
    links.new(add.outputs[0], output.inputs["Surface"])
    return material


def encode_light(light):
    vector = Vector(light).normalized()
    return (vector.x * 0.5 + 0.5, vector.y * 0.5 + 0.5, vector.z * 0.5 + 0.5, 1.0)


def hull_material():
    material = bpy.data.materials.new("HandOutline")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (0.02, 0.02, 0.03, 1.0)
    material.node_tree.links.new(emission.outputs[0], output.inputs["Surface"])
    material.use_backface_culling = True
    return material


def setup_scene():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = False
    scene.render.resolution_x = TILE
    scene.render.resolution_y = TILE
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    nodes = world.node_tree.nodes
    links = world.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputWorld")
    white = nodes.new("ShaderNodeBackground")
    white.inputs[0].default_value = (1.0, 1.0, 1.0, 1.0)
    ambient = nodes.new("ShaderNodeBackground")
    ambient.inputs[0].default_value = (1.0, 0.97, 0.95, 1.0)
    ambient.inputs[1].default_value = 0.05
    path = nodes.new("ShaderNodeLightPath")
    mix = nodes.new("ShaderNodeMixShader")
    links.new(path.outputs["Is Camera Ray"], mix.inputs[0])
    links.new(ambient.outputs[0], mix.inputs[1])
    links.new(white.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], output.inputs[0])
    scene.world = world

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 0.8
    sun_data.angle = math.radians(25)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(62), math.radians(-28), 0.0)
    scene.collection.objects.link(sun)

    camera_data = bpy.data.cameras.new("Camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = VIEW_SIZE
    camera_data.clip_end = 200.0
    camera = bpy.data.objects.new("Camera", camera_data)
    camera.location = (0.0, -50.0, 0.0)
    camera.rotation_euler = (math.radians(90), 0.0, 0.0)
    scene.collection.objects.link(camera)
    scene.camera = camera

    scene.render.use_freestyle = True
    scene.render.line_thickness_mode = "ABSOLUTE"
    scene.render.line_thickness = 1.0
    layer = bpy.context.view_layer
    layer.use_freestyle = True
    lineset = layer.freestyle_settings.linesets.new("Lines")
    lineset.select_by_visibility = True
    lineset.select_by_edge_types = True
    lineset.select_silhouette = True
    lineset.select_contour = True
    lineset.select_external_contour = True
    lineset.select_border = False
    lineset.select_crease = False
    style = bpy.data.linestyles.new("Ink")
    style.color = (0.015, 0.015, 0.025)
    style.thickness = LINE
    style.caps = "ROUND"
    style.use_length_min = True
    style.length_min = LINE_MIN_STROKE
    pressure = style.thickness_modifiers.new("Pressure", "CALLIGRAPHY")
    pressure.orientation = math.radians(50)
    pressure.thickness_min = LINE * 0.75
    pressure.thickness_max = LINE * 1.2
    lineset.linestyle = style


def hero_matrix(rotation, orbit=0.0):
    spin, tilt, roll = (math.radians(a) for a in rotation)
    turn = Matrix.Rotation(roll, 4, "Y") @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(spin, 4, "Z")
    # Центр кисти опускаем на ось вращения, чтобы она не уходила из кадра.
    return Matrix.Rotation(math.radians(orbit), 4, "Z") @ turn @ Matrix.Translation((0.0, 0.0, -0.25))


def read_png(path):
    image = bpy.data.images.load(path, check_existing=False)
    width, height = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)[::-1]
    bpy.data.images.remove(image)
    return pixels


def reference_tile(reference, box):
    x0, y0, x1, y1 = box
    crop = reference[y0:y1, x0:x1]
    size = max(crop.shape[:2])
    tile = np.ones((TILE, TILE, 4), dtype=np.float32)
    scale = TILE * 0.85 / size
    rows = ((np.arange(TILE) - TILE / 2) / scale + crop.shape[0] / 2).astype(int)
    cols = ((np.arange(TILE) - TILE / 2) / scale + crop.shape[1] / 2).astype(int)
    valid_r = (rows >= 0) & (rows < crop.shape[0])
    valid_c = (cols >= 0) & (cols < crop.shape[1])
    tile[np.ix_(valid_r, valid_c)] = crop[np.ix_(rows[valid_r], cols[valid_c])]
    return tile


def save_png(pixels, path):
    height, width = pixels.shape[:2]
    image = bpy.data.images.new("Sheet", width, height, alpha=False)
    image.pixels.foreach_set(pixels[::-1].ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_scene()
    skin = skin_material()
    outline = hull_material()
    palm = make_palm()
    hands = {name: build_pose(name, data, palm, skin) for name, data in POSES.items()}
    bpy.data.objects.remove(palm)
    for name, obj in hands.items():
        add_viewport_hull(obj, outline)
        print(f"[hand3d] {obj.name}: граней {len(obj.data.polygons)}")

    reference = read_png(REFERENCE)
    temp = os.path.join(OUT_DIR, "_tile.png")
    rows = []
    for name, data in POSES.items():
        for other, obj in hands.items():
            obj.hide_render = other != name
            obj.location = (0.0, 0.0, 0.0)
        row = [reference_tile(reference, data["box"])]
        for orbit in ORBIT:
            hands[name].matrix_world = hero_matrix(data["hero"], orbit)
            bpy.context.view_layer.update()
            bpy.context.scene.render.filepath = temp
            bpy.ops.render.render(write_still=True)
            row.append(read_png(temp))
        rows.append(np.concatenate(row, axis=1))
    os.remove(temp)
    save_png(np.concatenate(rows, axis=0), os.path.join(OUT_DIR, "hand_3d_views.png"))

    for index, (name, obj) in enumerate(hands.items()):
        obj.hide_render = False
        obj.matrix_world = Matrix.Translation((index * POSE_SPACING, 0.0, 0.0)) @ hero_matrix(POSES[name]["hero"])
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "hand_3d.blend"))
    print("[hand3d] готово:", OUT_DIR)


main()
