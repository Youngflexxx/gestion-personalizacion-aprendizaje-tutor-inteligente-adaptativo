"""Genera el icono de Solzen: estrella emergiendo del horizonte.

Representa el sol/estrella en su cenit: una estrella dorada casi saliendo
sobre la atmósfera de un planeta, con un haz tenue hacia arriba.
"""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "app"
ANDROID_RES = APP / "android" / "app" / "src" / "main" / "res"
WEB_ICONS = APP / "web" / "icons"
WEB = APP / "web"
OUT = APP / "assets" / "branding"

SIZE = 2048
SPACE_TOP = (20, 17, 52)
SPACE_BOTTOM = (66, 42, 138)
PLANET_TOP = (45, 27, 86)
PLANET_BOTTOM = (7, 5, 18)
STAR_CORE = (255, 249, 222)
STAR_EDGE = (255, 203, 92)
ATMO = (79, 227, 214)
ATMO_LIGHT = (196, 255, 247)


def diagonal_gradient(size: int) -> Image.Image:
    image = Image.new("RGB", (size, size))
    pixels = image.load()
    for y in range(size):
        for x in range(size):
            ratio = (x + y) / (2 * (size - 1))
            pixels[x, y] = tuple(
                round(SPACE_TOP[i] + (SPACE_BOTTOM[i] - SPACE_TOP[i]) * ratio)
                for i in range(3)
            )
    return image


def vertical_gradient(size: int, top: tuple, bottom: tuple) -> Image.Image:
    image = Image.new("RGB", (size, size))
    pixels = image.load()
    for y in range(size):
        ratio = y / (size - 1)
        color = tuple(
            round(top[i] + (bottom[i] - top[i]) * ratio) for i in range(3)
        )
        for x in range(size):
            pixels[x, y] = color
    return image


def tiny_stars(size: int) -> Image.Image:
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    rng = random.Random(19)
    for _ in range(110):
        x = rng.randint(0, size - 1)
        y = rng.randint(0, int(size * 0.66))
        radius = rng.choice([1, 1, 1, 2, 2, 3])
        alpha = rng.randint(60, 210)
        color = (235, 245, 255, alpha) if rng.random() > 0.3 else (196, 255, 247, alpha)
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color)
    # Un par de estrellas algo más grandes.
    for x, y, radius in [(410, 380, 4), (1580, 510, 3), (1690, 310, 2), (330, 750, 2)]:
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(255, 249, 222, 180))
    return layer


def star_polygon(center: tuple[int, int], outer: float, inner: float) -> list[tuple[float, float]]:
    cx, cy = center
    points: list[tuple[float, float]] = []
    for index in range(8):
        angle = math.radians(-90 + index * 45)
        radius = outer if index % 2 == 0 else inner
        points.append((cx + math.cos(angle) * radius, cy + math.sin(angle) * radius))
    return points


def star_layer(size: int, center: tuple[int, int]) -> Image.Image:
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)

    # Haz vertical tenue hacia el cenit.
    beam = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    beam_draw = ImageDraw.Draw(beam)
    cx, cy = center
    for y in range(0, cy):
        distance = (cy - y) / cy
        alpha = int(4 + 22 * (1 - distance))
        width = int(18 + 92 * distance)
        beam_draw.rectangle(
            (cx - width, y, cx + width, y + 1),
            fill=(255, 220, 150, alpha),
        )
    layer.alpha_composite(beam)

    # Glow cálido alrededor de la estrella.
    for radius, alpha in [
        (470, 10),
        (370, 16),
        (285, 24),
        (220, 34),
        (165, 46),
    ]:
        draw.ellipse(
            (cx - radius, cy - radius, cx + radius, cy + radius),
            fill=(255, 211, 120, alpha),
        )

    # Cuerpo de la estrella de cuatro puntas.
    outer = 300
    inner = 78
    draw.polygon(star_polygon(center, outer, inner), fill=STAR_EDGE)
    draw.polygon(
        star_polygon(center, outer * 0.72, inner * 0.68),
        fill=(255, 230, 160),
    )
    draw.polygon(
        star_polygon(center, outer * 0.42, inner * 0.42),
        fill=STAR_CORE,
    )
    return layer


def planet_layer(size: int, center_x: int, center_y: int, radius: int) -> Image.Image:
    planet = vertical_gradient(size, PLANET_TOP, PLANET_BOTTOM).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse(
        (center_x - radius, center_y - radius, center_x + radius, center_y + radius),
        fill=255,
    )
    planet.putalpha(mask)
    return planet


def atmosphere_layer(size: int, center_x: int, center_y: int, radius: int) -> Image.Image:
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    box = (center_x - radius, center_y - radius, center_x + radius, center_y + radius)
    # Halo exterior.
    for width, alpha, color in [
        (86, 10, ATMO),
        (58, 18, ATMO),
        (34, 34, ATMO),
        (18, 70, ATMO),
        (7, 190, ATMO_LIGHT),
        (2, 255, (235, 255, 251)),
    ]:
        draw.arc(box, start=180, end=360, fill=(*color, alpha), width=width)
    return layer


def glow_on_horizon(size: int, center_x: int, horizon_y: int) -> Image.Image:
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    # Resplandor cálido de la estrella reflejado sobre la atmósfera.
    for width, alpha in [(420, 12), (280, 20), (160, 30)]:
        draw.ellipse(
            (center_x - width, horizon_y - width // 3, center_x + width, horizon_y + width // 3),
            fill=(255, 205, 110, alpha),
        )
    return layer


def rounded_icon(size: int = 1024) -> Image.Image:
    image = diagonal_gradient(SIZE).convert("RGBA")
    image.alpha_composite(tiny_stars(SIZE))

    star_center = (SIZE // 2, int(SIZE * 0.665))
    image.alpha_composite(star_layer(SIZE, star_center))

    horizon_y = int(SIZE * 0.705)
    planet_radius = int(SIZE * 0.74)
    planet_center_y = horizon_y + planet_radius
    image.alpha_composite(
        planet_layer(SIZE, SIZE // 2, planet_center_y, planet_radius)
    )
    image.alpha_composite(
        atmosphere_layer(SIZE, SIZE // 2, planet_center_y, planet_radius)
    )
    image.alpha_composite(glow_on_horizon(SIZE, SIZE // 2, horizon_y))

    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, SIZE - 1, SIZE - 1),
        radius=int(SIZE * 0.225),
        fill=255,
    )
    image.putalpha(mask)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def maskable_icon(size: int = 512) -> Image.Image:
    image = diagonal_gradient(SIZE).convert("RGBA")
    image.alpha_composite(tiny_stars(SIZE))
    star_center = (SIZE // 2, int(SIZE * 0.63))
    image.alpha_composite(star_layer(SIZE, star_center))
    horizon_y = int(SIZE * 0.69)
    radius = int(SIZE * 0.70)
    image.alpha_composite(
        planet_layer(SIZE, SIZE // 2, horizon_y + radius, radius)
    )
    image.alpha_composite(
        atmosphere_layer(SIZE, SIZE // 2, horizon_y + radius, radius)
    )
    image.alpha_composite(glow_on_horizon(SIZE, SIZE // 2, horizon_y))
    # Para maskable, el fondo llega a los bordes y el sol queda en zona segura.
    return image.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    WEB_ICONS.mkdir(parents=True, exist_ok=True)

    master = rounded_icon(1024)
    master.save(OUT / "solzen_icon.png")
    master.save(OUT / "solzen_icon_1024.png")

    for density, size in {
        "mdpi": 48,
        "hdpi": 72,
        "xhdpi": 96,
        "xxhdpi": 144,
        "xxxhdpi": 192,
    }.items():
        target = ANDROID_RES / f"mipmap-{density}" / "ic_launcher.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        master.resize((size, size), Image.Resampling.LANCZOS).save(target)

    master.resize((192, 192), Image.Resampling.LANCZOS).save(WEB_ICONS / "Icon-192.png")
    master.resize((512, 512), Image.Resampling.LANCZOS).save(WEB_ICONS / "Icon-512.png")
    master.resize((64, 64), Image.Resampling.LANCZOS).save(WEB / "favicon.png")

    maskable = maskable_icon(512)
    maskable.resize((192, 192), Image.Resampling.LANCZOS).save(
        WEB_ICONS / "Icon-maskable-192.png"
    )
    maskable.save(WEB_ICONS / "Icon-maskable-512.png")

    print(f"Iconos generados en {OUT} y {WEB_ICONS}")


if __name__ == "__main__":
    main()
