# Белая мультяшная рука по листу из восьми ракурсов (assets/models/hand_white/reference.webp).
# Запуск:
# "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/build_hand_white.py
#
# Форма задана полем расстояний: ладонь, запястье, три пальца и большой палец плавно сливаются,
# поверхность снимается сеткой (surface nets), так что рука одна и замкнута, без пересечений.
#
# Единицы: 1 единица Blender равна 100 пикселям референса. Начало в центре среза запястья.
# +X вправо на первом ракурсе (большой палец в -X), -Y к камере первого ракурса, +Z к кончикам пальцев.
# Пальцы гладкие со стороны камеры и загибаются от неё. Числа ниже записаны как читаются на 3-м ракурсе,
# с Y наоборот (плюс значит к камере первого ракурса); field() это отражает.

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hand_white")
REFERENCE = os.path.join(OUT_DIR, "reference.webp")

GRID_STEP = 0.022
GRID_MIN = (-2.8, -1.45, -0.15)
GRID_MAX = (1.7, 1.45, 4.65)

# Сечения ладони: z, полуширина, край со стороны ладони (y), край с тыльной стороны (y).
PALM_PROFILE = (
    (0.70, 0.72, -0.56, 0.58),
    (1.20, 1.08, -0.70, 0.72),
    (1.60, 1.26, -0.78, 0.86),
    (2.00, 1.33, -0.72, 0.92),
    (2.40, 1.30, -0.58, 0.92),
    (2.80, 1.15, -0.32, 0.90),
    (3.00, 0.88, 0.02, 0.70),
)
PALM_POWER = 2.15
PROFILE_SAMPLES = 240
PROFILE_KERNEL = 21

WRIST_HALF = (0.76, 0.58)
WRIST_TOP = 1.05
WRIST_BEVEL = 0.07

FINGER_RADIUS = 0.44
FINGER_DEPTH_STRETCH = 1.1  # пальцы глубже, чем шире: так на боковых ракурсах
# Контрольные точки пальцев (x, y, z): кончики загнуты от камеры первого ракурса.
FINGERS = (
    ((-0.86, 0.18, 2.30), (-0.88, 0.28, 2.95), (-0.90, 0.34, 3.35), (-0.93, 0.20, 3.74), (-0.94, -0.04, 3.88), (-0.94, -0.24, 3.80)),
    ((0.00, 0.18, 2.30), (0.00, 0.28, 3.00), (0.00, 0.34, 3.40), (0.00, 0.20, 3.79), (0.00, -0.04, 3.93), (0.00, -0.26, 3.85)),
    ((0.86, 0.18, 2.30), (0.87, 0.28, 2.90), (0.88, 0.34, 3.28), (0.90, 0.20, 3.66), (0.90, -0.04, 3.80), (0.90, -0.22, 3.72)),
)
# Большой палец: (x, y, z, радиус).
THUMB = (
    (-0.40, -0.10, 1.30, 0.66),
    (-1.10, -0.18, 1.95, 0.60),
    (-1.55, -0.20, 2.22, 0.54),
    (-1.94, -0.20, 2.45, 0.50),
)

BLEND_FINGERS = 0.006
BLEND_PALM = 0.16
BLEND_DOME = 0.15
# Выпуклость ладони к камере первого ракурса: её верхний край виден поперёк основания пальцев.
DOME_CENTER = (0.0, 0.18, 1.86)
DOME_RADII = (1.32, 0.78, 1.12)
DOME_POWER = 3.0
BLEND_THUMB = 0.2
BLEND_WRIST = 0.10

SMOOTH_PASSES = 6
DECIMATE_RATIO = 0.2

BASE_COLOR = (0.82, 0.82, 0.82, 1.0)
ROUGHNESS = 0.75
SPECULAR = 0.2
WORLD_LIGHT = 0.26
KEY_LIGHT = 2.6

TILE = 512
RENDER_SCALE = 2
ORTHO = 5.12
SAMPLES = 96
TARGET = Vector((-0.3, 0.05, 2.15))
DISTANCE = 11.0

# Ракурсы: имя, азимут (плюс вправо от первого ракурса), высота, крен, зеркало на листе,
# область на референсе (x0, y0, x1, y1).
# На референсе 4-й и 8-й ракурсы зеркальны 3-му и 7-му: одной модели с одной камерой так не снять.
VIEWS = (
    ("Front", 0, -2, 0, False, (20, 0, 450, 512)),
    ("FrontHigh", 3, 10, 0, False, (470, 0, 870, 512)),
    ("ThumbSide", -86, 2, 0, False, (950, 0, 1170, 512)),
    ("ThumbSideMirror", -86, 2, 0, True, (1255, 0, 1470, 512)),
    ("Tips", 0, 60, 0, False, (30, 512, 440, 1024)),
    ("WristCut", 6, -46, 0, False, (450, 512, 790, 1024)),
    ("ThreeQuarter", -30, 6, -12, False, (800, 512, 1170, 1024)),
    ("ThreeQuarterMirror", -30, 6, -12, True, (1190, 512, 1530, 1024)),
)
EXTRA_VIEWS = (
    ("Back", 180, 0, 0),
    ("Right", 90, 0, 0),
    ("Top", 0, 89, 0),
    ("Bottom", 0, -89, 0),
    ("Perspective", 28, 16, 0),
)


def smooth_min(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smooth_max(a, b, k):
    return -smooth_min(-a, -b, k)


def catmull(points, steps=5):
    points = [np.array(p, dtype=np.float32) for p in points]
    full = [points[0] * 2 - points[1]] + points + [points[-1] * 2 - points[-2]]
    out = []
    for i in range(1, len(full) - 2):
        p0, p1, p2, p3 = full[i - 1 : i + 3]
        for s in range(steps):
            t = s / steps
            out.append(
                0.5
                * (
                    2 * p1
                    + (p2 - p0) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                    + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t
                )
            )
    out.append(points[-1])
    return out


def chain_distance(x, y, z, points):
    """Расстояние до цепочки конусов; каждая точка (x, y, z, радиус)."""
    best = None
    for a, b in zip(points[:-1], points[1:]):
        ax, ay, az = x - a[0], y - a[1], z - a[2]
        bx, by, bz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        t = np.clip((ax * bx + ay * by + az * bz) / max(bx * bx + by * by + bz * bz, 1e-6), 0.0, 1.0)
        d = np.sqrt((ax - bx * t) ** 2 + (ay - by * t) ** 2 + (az - bz * t) ** 2) - (a[3] + (b[3] - a[3]) * t)
        best = d if best is None else np.minimum(best, d)
    return best


def smooth_profile():
    """Плавные сечения ладони: иначе по ломаной на поверхности видны полосы."""
    profile = np.array(PALM_PROFILE, dtype=np.float32)
    dense_z = np.linspace(profile[0, 0], profile[-1, 0], PROFILE_SAMPLES)
    columns = [dense_z]
    kernel = np.hanning(PROFILE_KERNEL)
    kernel /= kernel.sum()
    half = PROFILE_KERNEL // 2
    for column in (1, 2, 3):
        dense = np.interp(dense_z, profile[:, 0], profile[:, column])
        padded = np.concatenate((np.full(half, dense[0]), dense, np.full(half, dense[-1])))
        columns.append(np.convolve(padded, kernel, mode="same")[half:-half])
    return np.stack(columns, axis=1).astype(np.float32)


def field(x, y, z):
    y = -y
    profile = smooth_profile()
    width = np.interp(z, profile[:, 0], profile[:, 1])
    front = np.interp(z, profile[:, 0], profile[:, 2])
    back = np.interp(z, profile[:, 0], profile[:, 3])
    center = (front + back) * 0.5
    depth = (back - front) * 0.5
    norm = (np.abs(x / width) ** PALM_POWER + np.abs((y - center) / depth) ** PALM_POWER) ** (1 / PALM_POWER)
    palm = (norm - 1.0) * np.minimum(width, depth)
    palm = smooth_max(palm, z - profile[-1, 0], 0.25)
    palm = smooth_max(palm, profile[0, 0] - z, 0.1)

    wrist_norm = np.sqrt((x / WRIST_HALF[0]) ** 2 + (y / WRIST_HALF[1]) ** 2)
    wrist = (wrist_norm - 1.0) * WRIST_HALF[1]
    wrist = smooth_max(wrist, z - WRIST_TOP, 0.05)
    wrist = smooth_max(wrist, -z, WRIST_BEVEL)

    fingers = None
    stretched = y / FINGER_DEPTH_STRETCH
    for path in FINGERS:
        points = [(p[0], p[1] / FINGER_DEPTH_STRETCH, p[2], FINGER_RADIUS) for p in catmull(path)]
        distance = chain_distance(x, stretched, z, points)
        fingers = distance if fingers is None else smooth_min(fingers, distance, BLEND_FINGERS)

    thumb_points = []
    raw = [np.array(p, dtype=np.float32) for p in THUMB]
    for point in catmull(raw):
        thumb_points.append(tuple(point))
    thumb = chain_distance(x, y, z, thumb_points)

    shape = smooth_min(palm, wrist, BLEND_WRIST)
    shape = smooth_min(shape, fingers, BLEND_PALM)
    dome = (
        (
            # Круглый контур на первом ракурсе и плоская вершина по глубине: без углов и без прямых краёв.
            (((x - DOME_CENTER[0]) / DOME_RADII[0]) ** 2 + ((z - DOME_CENTER[2]) / DOME_RADII[2]) ** 2)
            ** (DOME_POWER / 2.0)
            + np.abs((y - DOME_CENTER[1]) / DOME_RADII[1]) ** DOME_POWER
        )
        ** (1.0 / DOME_POWER)
        - 1.0
    ) * min(DOME_RADII)
    shape = smooth_min(shape, dome, BLEND_DOME)
    shape = smooth_min(shape, thumb, BLEND_THUMB)
    return smooth_max(shape, -z, WRIST_BEVEL)


def surface_nets(values, origin, step):
    """Сетка из квадов по полю: вершина в каждой пересечённой ячейке, грань на каждое пересечённое ребро."""
    inside = values < 0
    nx, ny, nz = values.shape
    corners = (
        inside[:-1, :-1, :-1].astype(np.uint8)
        + inside[1:, :-1, :-1]
        + inside[:-1, 1:, :-1]
        + inside[1:, 1:, :-1]
        + inside[:-1, :-1, 1:]
        + inside[1:, :-1, 1:]
        + inside[:-1, 1:, 1:]
        + inside[1:, 1:, 1:]
    )
    active = (corners > 0) & (corners < 8)
    ci, cj, ck = np.nonzero(active)
    index = -np.ones(active.shape, dtype=np.int64)
    index[ci, cj, ck] = np.arange(len(ci))

    offsets = np.array([(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)])
    edges = [(p, q) for p in range(8) for q in range(p + 1, 8) if np.abs(offsets[p] - offsets[q]).sum() == 1]
    total = np.zeros((len(ci), 3), dtype=np.float64)
    count = np.zeros(len(ci), dtype=np.float64)
    for p, q in edges:
        a = values[ci + offsets[p, 0], cj + offsets[p, 1], ck + offsets[p, 2]]
        b = values[ci + offsets[q, 0], cj + offsets[q, 1], ck + offsets[q, 2]]
        cross = (a < 0) != (b < 0)
        t = np.where(cross, a / np.where(cross, a - b, 1.0), 0.0)
        total[cross] += offsets[p][None, :] * (1 - t[cross, None]) + offsets[q][None, :] * t[cross, None]
        count[cross] += 1
    local = total / count[:, None]
    verts = (np.stack((ci, cj, ck), axis=1) + local) * step + np.array(origin)

    faces = []
    for axis in range(3):
        u, v = [(1, 2), (2, 0), (0, 1)][axis]
        low = [slice(None)] * 3
        high = [slice(None)] * 3
        low[axis] = slice(None, -1)
        high[axis] = slice(1, None)
        change = inside[tuple(low)] != inside[tuple(high)]
        positions = np.array(np.nonzero(change)).T
        positions = positions[(positions[:, u] > 0) & (positions[:, v] > 0)]
        limit = np.array([nx - 1, ny - 1, nz - 1])
        positions = positions[(positions[:, u] < limit[u]) & (positions[:, v] < limit[v])]
        du = np.zeros(3, dtype=int)
        dv = np.zeros(3, dtype=int)
        du[u] = 1
        dv[v] = 1
        a = index[tuple((positions - du - dv).T)]
        b = index[tuple((positions - dv).T)]
        c = index[tuple(positions.T)]
        d = index[tuple((positions - du).T)]
        forward = inside[tuple(positions.T)]
        for flag, w, e, r, t in zip(forward, a, b, c, d):
            faces.append((w, e, r, t) if flag else (t, r, e, w))
    return verts, faces


def repair_mesh(mesh):
    """Упрощение иногда оставляет лишнее ребро: убираем грани на рёбрах с тремя гранями и закрываем дыры."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for _ in range(4):
        crowded = [e for e in bm.edges if len(e.link_faces) > 2]
        if crowded:
            bmesh.ops.delete(bm, geom=list({f for e in crowded for f in e.link_faces}), context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(bm, geom=loose, context="VERTS")
        open_edges = [e for e in bm.edges if len(e.link_faces) == 1]
        if not open_edges and not crowded:
            break
        if open_edges:
            bmesh.ops.holes_fill(bm, edges=open_edges, sides=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def build_mesh():
    xs = np.arange(GRID_MIN[0], GRID_MAX[0], GRID_STEP, dtype=np.float32)
    ys = np.arange(GRID_MIN[1], GRID_MAX[1], GRID_STEP, dtype=np.float32)
    zs = np.arange(GRID_MIN[2], GRID_MAX[2], GRID_STEP, dtype=np.float32)
    x, y, z = np.meshgrid(xs, ys, zs, indexing="ij")
    values = field(x, y, z)
    verts, faces = surface_nets(values, GRID_MIN, GRID_STEP)

    mesh = bpy.data.meshes.new("Hand")
    mesh.from_pydata(verts.tolist(), [], [tuple(int(i) for i in f) for f in faces])
    mesh.update()
    obj = bpy.data.objects.new("Hand", mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.5
    smooth.iterations = SMOOTH_PASSES
    bpy.ops.object.modifier_apply(modifier=smooth.name)
    decimate = obj.modifiers.new("Decimate", "DECIMATE")
    decimate.ratio = DECIMATE_RATIO
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    obj.select_set(False)
    repair_mesh(obj.data)
    obj.data.polygons.foreach_set("use_smooth", np.ones(len(obj.data.polygons), dtype=bool))
    obj.data.update()
    return obj


def white_material():
    material = bpy.data.materials.new("HandWhite")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    principled = nodes.new("ShaderNodeBsdfPrincipled")
    principled.inputs["Base Color"].default_value = BASE_COLOR
    principled.inputs["Roughness"].default_value = ROUGHNESS
    principled.inputs["Specular IOR Level"].default_value = SPECULAR
    material.node_tree.links.new(principled.outputs[0], output.inputs["Surface"])
    return material


def setup_scene():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.render.resolution_x = TILE * RENDER_SCALE
    scene.render.resolution_y = TILE * RENDER_SCALE
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    # Фон чёрный только для камеры; рассеянный свет руку освещает.
    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    nodes = world.node_tree.nodes
    links = world.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputWorld")
    black = nodes.new("ShaderNodeBackground")
    black.inputs[0].default_value = (0.0, 0.0, 0.0, 1.0)
    ambient = nodes.new("ShaderNodeBackground")
    ambient.inputs[0].default_value = (1.0, 1.0, 1.0, 1.0)
    ambient.inputs[1].default_value = WORLD_LIGHT
    path = nodes.new("ShaderNodeLightPath")
    mix = nodes.new("ShaderNodeMixShader")
    links.new(path.outputs["Is Camera Ray"], mix.inputs[0])
    links.new(ambient.outputs[0], mix.inputs[1])
    links.new(black.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], output.inputs[0])
    scene.world = world

    sun_data = bpy.data.lights.new("Key", "SUN")
    sun_data.energy = KEY_LIGHT
    sun_data.angle = math.radians(40)
    sun = bpy.data.objects.new("Key", sun_data)
    scene.collection.objects.link(sun)
    return sun


def make_camera(name, azimuth, elevation, roll):
    data = bpy.data.cameras.new(name)
    data.type = "PERSP"
    data.sensor_width = 36.0
    data.lens = 36.0 * DISTANCE / ORTHO
    data.clip_end = 200.0
    camera = bpy.data.objects.new(f"Cam_{name}", data)
    a = math.radians(azimuth)
    e = math.radians(elevation)
    offset = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * DISTANCE
    camera.location = TARGET + offset
    camera.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()
    camera.rotation_euler.rotate_axis("Z", math.radians(roll))
    bpy.context.scene.collection.objects.link(camera)
    return camera


def render_view(camera, sun, path):
    scene = bpy.context.scene
    scene.camera = camera
    # Свет идёт от камеры чуть сверху и слева, как на всех ракурсах референса.
    sun.rotation_euler = camera.rotation_euler
    sun.rotation_euler.rotate_axis("X", math.radians(12))
    sun.rotation_euler.rotate_axis("Y", math.radians(-8))
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def read_png(path):
    image = bpy.data.images.load(path, check_existing=False)
    width, height = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)[::-1, :, :3]
    bpy.data.images.remove(image)
    return pixels


def save_png(pixels, path):
    height, width = pixels.shape[:2]
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = pixels
    image = bpy.data.images.new("Out", width, height, alpha=False)
    image.pixels.foreach_set(rgba[::-1].ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def centered(pixels, size):
    """Вписывает картинку в квадрат так, чтобы центр масс маски был в середине."""
    mask = pixels.mean(axis=2) > 0.25
    rows, cols = np.nonzero(mask)
    canvas = np.zeros((size, size, 3), dtype=np.float32)
    if len(rows) == 0:
        return canvas
    shift_r = int(round(size / 2 - rows.mean()))
    shift_c = int(round(size / 2 - cols.mean()))
    for r in range(pixels.shape[0]):
        target = r + shift_r
        if 0 <= target < size:
            low = max(0, -shift_c)
            high = min(pixels.shape[1], size - shift_c)
            canvas[target, low + shift_c : high + shift_c] = pixels[r, low:high]
    return canvas


def iou(a, b):
    ma = a.mean(axis=2) > 0.25
    mb = b.mean(axis=2) > 0.25
    return (ma & mb).sum() / max((ma | mb).sum(), 1)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sun = setup_scene()
    hand = build_mesh()
    hand.data.materials.append(white_material())
    triangles = sum(len(p.vertices) - 2 for p in hand.data.polygons)
    size = hand.dimensions
    edge_uses = {}
    for polygon in hand.data.polygons:
        for key in polygon.edge_keys:
            edge_uses[key] = edge_uses.get(key, 0) + 1
    open_edges = sum(1 for uses in edge_uses.values() if uses != 2)
    print(f"[hand] треугольников {triangles}, размер {size.x:.2f} x {size.y:.2f} x {size.z:.2f}, незамкнутых рёбер {open_edges}")

    reference = read_png(REFERENCE)
    temp = os.path.join(OUT_DIR, "_tile.png")
    ref_tiles = []
    own_tiles = []
    cameras = {}
    for name, azimuth, elevation, roll, mirror, box in VIEWS:
        camera = cameras.get((azimuth, elevation, roll))
        if camera is None:
            camera = make_camera(name, azimuth, elevation, roll)
            cameras[(azimuth, elevation, roll)] = camera
        render_view(camera, sun, temp)
        shot = read_png(temp)
        shot = shot.reshape(TILE, RENDER_SCALE, TILE, RENDER_SCALE, 3).mean(axis=(1, 3))
        if mirror:
            shot = shot[:, ::-1]
        x0, y0, x1, y1 = box
        own = centered(shot, TILE)
        ref = centered(reference[y0:y1, x0:x1], TILE)
        own_tiles.append(own)
        ref_tiles.append(ref)
        print(f"[hand] {name}: совпадение силуэта {iou(own, ref):.3f}")

    def grid(tiles):
        return np.concatenate(
            (np.concatenate(tiles[:4], axis=1), np.concatenate(tiles[4:], axis=1)), axis=0
        )

    save_png(grid(own_tiles), os.path.join(OUT_DIR, "hand_views_8.png"))
    overlay = np.concatenate(
        (
            np.concatenate(ref_tiles[:4], axis=1),
            np.concatenate(own_tiles[:4], axis=1),
            np.concatenate(ref_tiles[4:], axis=1),
            np.concatenate(own_tiles[4:], axis=1),
        ),
        axis=0,
    )
    save_png(overlay, os.path.join(OUT_DIR, "hand_compare.png"))

    extra_tiles = []
    for name, azimuth, elevation, roll in EXTRA_VIEWS:
        camera = make_camera(name, azimuth, elevation, roll)
        render_view(camera, sun, temp)
        shot = read_png(temp)
        extra_tiles.append(shot.reshape(TILE, RENDER_SCALE, TILE, RENDER_SCALE, 3).mean(axis=(1, 3)))
        if name == "Perspective":
            save_png(shot, os.path.join(OUT_DIR, "hand_final.png"))
    save_png(np.concatenate(extra_tiles, axis=1), os.path.join(OUT_DIR, "hand_checks.png"))
    os.remove(temp)

    bpy.context.scene.camera = make_camera("Default", 0, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "hand_white.blend"))
    print("[hand] готово:", OUT_DIR)


main()
