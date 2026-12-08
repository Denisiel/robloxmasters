# Вырезает спрайты рук 9, 10 и 11 из листа владельца и делает зеркальные копии.
# Запуск: python -I tools/cut_hand_sprites.py <путь к листу PNG>
#
# Фон убирается заливкой от краёв вырезки, а не по цвету: тёмный контур и точки
# дизеринга внутри руки остаются. На листе тыльная сторона левой руки (большой палец справа),
# поэтому исходник идёт в Left, зеркальная копия в Right.

import os
import sys
from collections import deque

from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "hands")

# Границы в долях листа (x0, y0, x1, y1). Чуть шире заданных: те обрезали точки у запястья
# и левый палец спрайта 10.
BOXES = {
    9: (0.005, 0.53, 0.175, 0.735),
    10: (0.26, 0.50, 0.455, 0.735),
    11: (0.515, 0.56, 0.66, 0.735),
}
# Пиксель считается фоном, если все каналы не ярче этого значения.
BACKGROUND_MAX = 28
# Поле вокруг руки после обрезки по непрозрачным пикселям.
PADDING = 2


def is_background(pixel):
    return max(pixel[:3]) <= BACKGROUND_MAX


def remove_background(image):
    """Заливка от всех краёв: прозрачным становится только фон, связанный с краем."""
    image = image.convert("RGBA")
    width, height = image.size
    pixels = image.load()
    seen = bytearray(width * height)
    queue = deque()
    for x in range(width):
        queue.append((x, 0))
        queue.append((x, height - 1))
    for y in range(height):
        queue.append((0, y))
        queue.append((width - 1, y))
    while queue:
        x, y = queue.popleft()
        index = y * width + x
        if seen[index]:
            continue
        seen[index] = 1
        if not is_background(pixels[x, y]):
            continue
        pixels[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < width and 0 <= ny < height and not seen[ny * width + nx]:
                queue.append((nx, ny))
    return image


def trim(image):
    box = image.getchannel("A").getbbox()
    if box is None:
        return image
    x0, y0, x1, y1 = box
    width, height = image.size
    return image.crop((max(x0 - PADDING, 0), max(y0 - PADDING, 0), min(x1 + PADDING, width), min(y1 + PADDING, height)))


def main():
    if len(sys.argv) != 2:
        sys.exit("укажи путь к листу спрайтов")
    sheet = Image.open(sys.argv[1]).convert("RGB")
    width, height = sheet.size
    os.makedirs(OUT_DIR, exist_ok=True)
    for number, (x0, y0, x1, y1) in BOXES.items():
        crop = sheet.crop((round(x0 * width), round(y0 * height), round(x1 * width), round(y1 * height)))
        left = trim(remove_background(crop))
        right = ImageOps.mirror(left)
        left.save(os.path.join(OUT_DIR, f"Hand{number}_Left.png"))
        right.save(os.path.join(OUT_DIR, f"Hand{number}_Right.png"))
        print(f"[sprites] {number}: {left.size[0]} x {left.size[1]}")


main()
