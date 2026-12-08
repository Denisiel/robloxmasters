# Объёмные руки прямо по референсу: форма, линии и тень берутся из картинки, а каждый участок
# между чёрными линиями надувается отдельно, поэтому пальцы получаются отдельными буграми.
# Запуск:
# "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/build_hand_relief.py
#
# Руки видны с лица и под углом; это рельеф с обеих сторон, а не полная анатомия кисти.
# Масштаб: 100 пикселей референса равны 1 единице Blender. К камере идёт -Y.

import math
import os

import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hand_sheet")
REFERENCE = os.path.join(OUT_DIR, "reference.webp")
ATLAS_NAME = "hand_relief_atlas.png"

UPSCALE = 4
PIXELS_PER_UNIT = 100.0
SOURCE_BLUR = 2.0
PINK_BLUR = 4.0
LINE_REACH = 5.5  # на сколько пикселей референса контур отходит от кожи
MIN_AREA = 500
MIN_SKIN = 250
MAX_HOLE = 60  # меньшие дырки в маске это зазор между линией и кожей, настоящие просветы больше
# Кисти, от которых без микрофона остаются обрывки: центры на референсе.
SKIP_CENTERS = ((282, 235), (706, 762), (704, 802))
SKIP_REACH = 18
CREAM_RATIO = 0.80  # отношение G к R: выше кремовая кожа, ниже розовая

BODY_RADIUS = 26.0
DETAIL_RADIUS = 11.0
BODY_WEIGHT = 0.36
DETAIL_WEIGHT = 0.8
BACK_DEPTH = 0.75
HEIGHT_BLUR_PASSES = 5
BOUNDARY_SMOOTH_PASSES = 5

COLOR_CREAM = (1.0, 0.89, 0.76)
COLOR_PINK = (0.98, 0.62, 0.54)
COLOR_LINE = (0.03, 0.03, 0.05)

RENDER_PIXELS = 1660
SAMPLES = 32
ANGLE_SPIN = 38.0
ANGLE_TILT = 12.0


def load_reference():
    image = bpy.data.images.load(REFERENCE)
    width, height = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)
    return pixels[::-1, :, :3]


def upscale(image, factor):
    height, width = image.shape[:2]
    rows = (np.arange(height * factor) + 0.5) / factor - 0.5
    cols = (np.arange(width * factor) + 0.5) / factor - 0.5
    r0 = np.clip(np.floor(rows).astype(int), 0, height - 2)
    c0 = np.clip(np.floor(cols).astype(int), 0, width - 2)
    fr = np.clip(rows - r0, 0, 1)[:, None, None]
    fc = np.clip(cols - c0, 0, 1)[None, :, None]
    top = image[r0][:, c0] * (1 - fc) + image[r0][:, c0 + 1] * fc
    bottom = image[r0 + 1][:, c0] * (1 - fc) + image[r0 + 1][:, c0 + 1] * fc
    return top * (1 - fr) + bottom * fr


def blur(field, sigma):
    height, width = field.shape
    fy = np.fft.fftfreq(height)[:, None]
    fx = np.fft.rfftfreq(width)[None, :]
    gain = np.exp(-2.0 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(field) * gain, s=field.shape).astype(np.float32)


def dilate_disk(mask, radius):
    size = int(radius) + 1
    kernel = np.zeros(mask.shape, dtype=np.float32)
    for dy in range(-size, size + 1):
        for dx in range(-size, size + 1):
            if dx * dx + dy * dy <= radius * radius:
                kernel[dy % mask.shape[0], dx % mask.shape[1]] = 1.0
    result = np.fft.irfft2(np.fft.rfft2(mask.astype(np.float32)) * np.fft.rfft2(kernel), s=mask.shape)
    return result > 0.5


def classify(image):
    """Чистые маски: кожа кремовая, кожа розовая и линии, без полутонов исходной картинки."""
    smooth = np.stack([blur(image[:, :, c], SOURCE_BLUR) for c in range(3)], axis=2)
    r, g, b = smooth[:, :, 0], smooth[:, :, 1], smooth[:, :, 2]
    lum = (r + g + b) / 3.0
    skin = ((r - b) > 0.12) & (lum > 0.42)
    dark = lum <= 0.42
    blue = (b - r) > 0.06
    # Полутон между линией и кожей тоже относится к линии, иначе в сетке остаются щели.
    ink = (dark & ~blue) | ((lum < 0.82) & ~skin & ~blue)
    near_skin = dilate_disk(skin, LINE_REACH * UPSCALE)
    mask = (skin | ink) & near_skin
    ratio = g / np.maximum(r, 1e-3)
    pink = blur((skin & (ratio < CREAM_RATIO)).astype(np.float32), PINK_BLUR) > 0.5
    pink &= skin
    return mask, skin, pink


def downsample(mask, factor):
    height, width = mask.shape
    small = mask.reshape(height // factor, factor, width // factor, factor).mean(axis=(1, 3))
    return small > 0.5


def components(mask):
    """Связные области в порядке чтения листа: сверху вниз, слева направо."""
    labels = np.zeros(mask.shape, dtype=np.int32)
    found = []
    height, width = mask.shape
    current = 0
    for start_r, start_c in zip(*np.nonzero(mask)):
        if labels[start_r, start_c]:
            continue
        current += 1
        labels[start_r, start_c] = current
        stack = [(start_r, start_c)]
        cells = []
        while stack:
            r, c = stack.pop()
            cells.append((r, c))
            for nr, nc in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
                if 0 <= nr < height and 0 <= nc < width and mask[nr, nc] and not labels[nr, nc]:
                    labels[nr, nc] = current
                    stack.append((nr, nc))
        found.append(np.array(cells))
    return found


def distance_1d(values):
    """Точное расстояние в квадрате вдоль строки (Фельценшвальб)."""
    size = len(values)
    out = np.zeros(size, dtype=np.float64)
    locations = [0] * size
    bounds = [0.0] * (size + 1)
    k = 0
    bounds[0] = -1e20
    bounds[1] = 1e20
    for q in range(1, size):
        s = ((values[q] + q * q) - (values[locations[k]] + locations[k] ** 2)) / (2 * (q - locations[k]))
        while s <= bounds[k]:
            k -= 1
            s = ((values[q] + q * q) - (values[locations[k]] + locations[k] ** 2)) / (2 * (q - locations[k]))
        k += 1
        locations[k] = q
        bounds[k] = s
        bounds[k + 1] = 1e20
    k = 0
    for q in range(size):
        while bounds[k + 1] < q:
            k += 1
        out[q] = (q - locations[k]) ** 2 + values[locations[k]]
    return out


def distance_inside(mask):
    """Расстояние каждой клетки маски до ближайшей клетки вне маски."""
    field = np.where(mask, 1e12, 0.0)
    field = np.apply_along_axis(distance_1d, 0, field)
    field = np.apply_along_axis(distance_1d, 1, field)
    return np.sqrt(field)


def round_profile(distance, radius):
    clipped = np.minimum(distance, radius)
    return np.sqrt(clipped * (2 * radius - clipped))


def height_field(mask, skin):
    pad_mask = np.pad(mask, 1)
    pad_skin = np.pad(skin & mask, 1)
    body = round_profile(distance_inside(pad_mask), BODY_RADIUS)
    detail = round_profile(distance_inside(pad_skin), DETAIL_RADIUS)
    field = BODY_WEIGHT * body + DETAIL_WEIGHT * detail
    for _ in range(HEIGHT_BLUR_PASSES):
        smooth = field.copy()
        smooth[1:-1, 1:-1] = (
            field[1:-1, 1:-1] * 4
            + field[:-2, 1:-1]
            + field[2:, 1:-1]
            + field[1:-1, :-2]
            + field[1:-1, 2:]
        ) / 8.0
        field = smooth
    return field[1:-1, 1:-1] * mask


def build_mesh(name, mask, skin, top, left, material, collection, sheet_size):
    height, width = mask.shape
    field = height_field(mask, skin)
    count = np.zeros((height + 1, width + 1), dtype=np.int32)
    total = np.zeros((height + 1, width + 1), dtype=np.float64)
    for dr, dc in ((0, 0), (0, 1), (1, 0), (1, 1)):
        count[dr : height + dr, dc : width + dc] += mask
        total[dr : height + dr, dc : width + dc] += field
    used = count > 0
    boundary = used & (count < 4)
    corner_height = np.where(boundary | ~used, 0.0, total / np.maximum(count, 1))

    center_r = height / 2.0
    center_c = width / 2.0
    front = -np.ones(used.shape, dtype=np.int64)
    back = -np.ones(used.shape, dtype=np.int64)
    verts = []
    uvs = []

    def add_vertex(r, c, depth):
        verts.append(
            (
                (c - center_c) / PIXELS_PER_UNIT,
                depth / PIXELS_PER_UNIT,
                (center_r - r) / PIXELS_PER_UNIT,
            )
        )
        uvs.append(((c + left) / sheet_size, 1.0 - (r + top) / sheet_size))
        return len(verts) - 1

    for r, c in zip(*np.nonzero(used)):
        front[r, c] = add_vertex(r, c, -corner_height[r, c])
    for r, c in zip(*np.nonzero(used & ~boundary)):
        back[r, c] = add_vertex(r, c, corner_height[r, c] * BACK_DEPTH)
    back = np.where(back < 0, front, back)

    faces = []
    outline_edges = {}
    for r, c in zip(*np.nonzero(mask)):
        a, b, d, e = front[r + 1, c], front[r + 1, c + 1], front[r, c + 1], front[r, c]
        faces.append((a, b, d, e))
        faces.append((back[r, c], back[r, c + 1], back[r + 1, c + 1], back[r + 1, c]))
        for edge in ((a, b), (b, d), (d, e), (e, a)):
            key = (min(edge), max(edge))
            outline_edges[key] = outline_edges.get(key, 0) + 1

    # Сглаживание контура снимает ступеньки сетки; UV остаются на месте, снаружи в атласе чёрный цвет.
    neighbors = {}
    for (a, b), uses in outline_edges.items():
        if uses == 1:
            neighbors.setdefault(a, []).append(b)
            neighbors.setdefault(b, []).append(a)
    positions = np.array(verts, dtype=np.float64)
    keys = list(neighbors)
    for _ in range(BOUNDARY_SMOOTH_PASSES):
        updated = {v: positions[neighbors[v]].mean(axis=0) for v in keys}
        for v in keys:
            positions[v] = positions[v] * 0.5 + updated[v] * 0.5

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(positions.tolist(), [], [tuple(int(i) for i in face) for face in faces])
    mesh.update()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    loop_verts = np.zeros(len(mesh.loops), dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", loop_verts)
    uv_layer.data.foreach_set("uv", np.array(uvs, dtype=np.float32)[loop_verts].ravel())
    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.materials.append(material)
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = (
        (left + center_c - sheet_size / 2.0) / PIXELS_PER_UNIT,
        0.0,
        (sheet_size / 2.0 - top - center_r) / PIXELS_PER_UNIT,
    )
    collection.objects.link(obj)
    return obj


def save_atlas(mask, skin, pink):
    atlas = np.empty(mask.shape + (4,), dtype=np.float32)
    atlas[:] = COLOR_LINE + (1.0,)
    atlas[skin & mask] = COLOR_CREAM + (1.0,)
    atlas[pink & mask] = COLOR_PINK + (1.0,)
    height, width = mask.shape
    image = bpy.data.images.new("HandAtlas", width, height, alpha=False)
    image.pixels.foreach_set(atlas[::-1].ravel())
    image.filepath_raw = os.path.join(OUT_DIR, ATLAS_NAME)
    image.file_format = "PNG"
    image.save()
    image.filepath = os.path.join(OUT_DIR, ATLAS_NAME)
    image.source = "FILE"
    image.reload()
    image.pack()
    return image


def make_material(image):
    material = bpy.data.materials.new("HandRelief")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    principled = nodes.new("ShaderNodeBsdfPrincipled")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    principled.inputs["Roughness"].default_value = 0.5
    principled.inputs["Specular IOR Level"].default_value = 0.25
    links.new(texture.outputs["Color"], principled.inputs["Base Color"])
    links.new(principled.outputs[0], output.inputs["Surface"])
    return material


def setup_scene(sheet_size):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = False
    scene.render.resolution_x = RENDER_PIXELS
    scene.render.resolution_y = RENDER_PIXELS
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
    ambient.inputs[1].default_value = 0.62
    path = nodes.new("ShaderNodeLightPath")
    mix = nodes.new("ShaderNodeMixShader")
    links.new(path.outputs["Is Camera Ray"], mix.inputs[0])
    links.new(ambient.outputs[0], mix.inputs[1])
    links.new(white.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], output.inputs[0])
    scene.world = world

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 1.5
    sun_data.angle = math.radians(25)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(62), math.radians(-28), 0.0)
    scene.collection.objects.link(sun)

    camera_data = bpy.data.cameras.new("Camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = sheet_size / PIXELS_PER_UNIT
    camera_data.clip_end = 200.0
    camera = bpy.data.objects.new("Camera", camera_data)
    camera.location = (0.0, -50.0, 0.0)
    camera.rotation_euler = (math.radians(90), 0.0, 0.0)
    scene.collection.objects.link(camera)
    scene.camera = camera


def is_skipped(cells):
    top, left = cells.min(axis=0)
    bottom, right = cells.max(axis=0) + 1
    center = (left + (right - left) // 2, top + (bottom - top) // 2)
    return any(abs(center[0] - x) <= SKIP_REACH and abs(center[1] - y) <= SKIP_REACH for x, y in SKIP_CENTERS)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source = load_reference()
    sheet_size = source.shape[0]
    big = upscale(source, UPSCALE)
    mask, skin, pink = classify(big)
    image = save_atlas(mask, skin, pink)
    material = make_material(image)
    setup_scene(sheet_size)
    collection = bpy.data.collections.new("Hands")
    bpy.context.scene.collection.children.link(collection)

    mask_small = downsample(mask, UPSCALE)
    skin_small = downsample(skin, UPSCALE)
    for hole in components(~mask_small):
        if len(hole) < MAX_HOLE:
            mask_small[hole[:, 0], hole[:, 1]] = True
    pieces = [cells for cells in components(mask_small) if len(cells) >= MIN_AREA]
    pieces = [cells for cells in pieces if not is_skipped(cells)]
    pieces = [cells for cells in pieces if skin_small[cells[:, 0], cells[:, 1]].sum() >= MIN_SKIN]
    pieces.sort(key=lambda cells: (round(cells[:, 0].mean() / 70.0), cells[:, 1].mean()))

    objects = []
    for index, cells in enumerate(pieces, start=1):
        top, left = cells.min(axis=0)
        bottom, right = cells.max(axis=0) + 1
        piece = np.zeros((bottom - top, right - left), dtype=bool)
        piece[cells[:, 0] - top, cells[:, 1] - left] = True
        crop_skin = skin_small[top:bottom, left:right]
        obj = build_mesh(f"Hand_{index:02d}", piece, crop_skin, int(top), int(left), material, collection, sheet_size)
        objects.append(obj)
        print(f"[relief] {obj.name}: центр {left + (right - left) // 2},{top + (bottom - top) // 2}, граней {len(obj.data.polygons)}")

    render(os.path.join(OUT_DIR, "hand_relief_front.png"))
    for obj in objects:
        obj.rotation_euler = (math.radians(ANGLE_TILT), 0.0, math.radians(ANGLE_SPIN))
    render(os.path.join(OUT_DIR, "hand_relief_angle.png"))
    for obj in objects:
        obj.rotation_euler = (0.0, 0.0, 0.0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "hand_relief.blend"), relative_remap=False)
    print(f"[relief] рук {len(objects)}, готово: {OUT_DIR}")


main()
