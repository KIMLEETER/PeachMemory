from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
ASSETS_DIR = ROOT / "Assets"
PNG_PATH = ASSETS_DIR / "AppIcon.png"
ICNS_PATH = ASSETS_DIR / "AppIcon.icns"
SIZE = 1024


def lerp_color(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def build_background() -> Image.Image:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 255))
    rounded = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(rounded).rounded_rectangle((30, 30, SIZE - 30, SIZE - 30), radius=230, fill=255)

    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.ellipse((70, 40, 640, 520), fill=(255, 255, 255, 22))
    glow_draw.ellipse((250, 600, 920, 980), fill=(255, 255, 255, 10))
    glow = glow.filter(ImageFilter.GaussianBlur(70))

    vignette = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    vig_draw = ImageDraw.Draw(vignette)
    vig_draw.rounded_rectangle((30, 30, SIZE - 30, SIZE - 30), radius=230, fill=(8, 8, 8, 255))
    vig_draw.rounded_rectangle((44, 44, SIZE - 44, SIZE - 44), radius=220, fill=(17, 17, 17, 255))

    image = Image.alpha_composite(vignette, glow)
    image.putalpha(rounded)
    return image


def build_peach_body() -> Image.Image:
    width, height = 500, 560
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    body_mask = Image.new("L", (width, height), 0)
    body_draw = ImageDraw.Draw(body_mask)
    body_draw.ellipse((20, 18, width - 20, height - 20), fill=255)
    body_mask = body_mask.filter(ImageFilter.GaussianBlur(0.5))

    left_color = (235, 76, 67)
    center_color = (231, 148, 69)
    right_color = (153, 223, 84)
    top_glow = (255, 238, 214)

    pixels = image.load()
    mask_pixels = body_mask.load()
    cx, cy = width * 0.42, height * 0.30

    for y in range(height):
        for x in range(width):
            alpha = mask_pixels[x, y]
            if alpha == 0:
                continue

            t = x / max(width - 1, 1)
            if t < 0.52:
                base = lerp_color(left_color, center_color, min(t / 0.52, 1))
            else:
                base = lerp_color(center_color, right_color, min((t - 0.52) / 0.48, 1))

            dx = (x - cx) / width
            dy = (y - cy) / height
            dist = math.sqrt(dx * dx + dy * dy)
            highlight = max(0.0, 1 - dist * 3.8)
            bottom_shadow = max(0.0, (y / height) - 0.48) * 0.8
            edge_shadow = abs((x / width) - 0.5) * 0.20

            color = []
            for i in range(3):
                value = base[i]
                value = value * (1 - bottom_shadow) * (1 - edge_shadow)
                value = value * (1 - highlight * 0.12) + top_glow[i] * (highlight * 0.12)
                color.append(max(0, min(255, int(round(value)))))

            pixels[x, y] = (*color, alpha)

    seam = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    seam_draw = ImageDraw.Draw(seam)
    seam_points = [
        (width * 0.50, 18),
        (width * 0.57, height * 0.22),
        (width * 0.56, height * 0.52),
        (width * 0.50, height - 16),
        (width * 0.47, height * 0.74),
        (width * 0.45, height * 0.36),
    ]
    seam_draw.polygon(seam_points, fill=(72, 48, 20, 92))
    seam = seam.filter(ImageFilter.GaussianBlur(10))
    image = Image.alpha_composite(image, seam)

    highlight = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    h_draw = ImageDraw.Draw(highlight)
    h_draw.ellipse((60, 42, 250, 230), fill=(255, 255, 255, 105))
    h_draw.ellipse((130, 70, 300, 250), fill=(255, 255, 255, 55))
    highlight = highlight.filter(ImageFilter.GaussianBlur(20))
    image = Image.alpha_composite(image, highlight)

    return image


def build_leaf() -> Image.Image:
    width, height = 240, 150
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.polygon(
        [(20, 96), (78, 28), (180, 20), (222, 74), (130, 132)],
        fill=(110, 173, 72, 255),
    )
    draw.line((44, 94, 180, 56), fill=(187, 231, 165, 150), width=3)
    for offset in (0, 12, 24):
        draw.line((86 + offset, 70, 64 + offset, 112), fill=(187, 231, 165, 80), width=2)

    image = image.filter(ImageFilter.GaussianBlur(0.6))
    return image.rotate(-18, resample=Image.Resampling.BICUBIC, expand=True)


def build_icon() -> Image.Image:
    background = build_background()
    peach = build_peach_body()
    leaf = build_leaf()

    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.ellipse((300, 710, 730, 860), fill=(0, 0, 0, 135))
    shadow = shadow.filter(ImageFilter.GaussianBlur(34))
    background = Image.alpha_composite(background, shadow)

    icon = background.copy()
    icon.alpha_composite(peach, (262, 226))

    stem = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    stem_draw = ImageDraw.Draw(stem)
    stem_draw.rounded_rectangle((494, 210, 528, 292), radius=12, fill=(82, 49, 28, 255))
    stem = stem.filter(ImageFilter.GaussianBlur(0.4))
    icon = Image.alpha_composite(icon, stem)

    leaf_position = (350, 150)
    icon.alpha_composite(leaf, leaf_position)

    gloss = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gloss_draw = ImageDraw.Draw(gloss)
    gloss_draw.rounded_rectangle((38, 38, SIZE - 38, SIZE * 0.46), radius=220, fill=(255, 255, 255, 18))
    gloss = gloss.filter(ImageFilter.GaussianBlur(44))
    icon = Image.alpha_composite(icon, gloss)

    reflection = icon.crop((235, 238, 792, 790)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    reflection = reflection.resize((500, 220), Image.Resampling.LANCZOS)
    alpha = reflection.getchannel("A").point(lambda value: int(value * 0.13))
    fade = Image.linear_gradient("L").rotate(90, expand=True).resize(reflection.size)
    alpha = ImageChops.multiply(alpha, fade)
    reflection.putalpha(alpha)
    icon.alpha_composite(reflection, (270, 760))

    return icon


def write_icns(source: Image.Image) -> None:
    source.save(
        ICNS_PATH,
        sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)],
    )


def main() -> None:
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    icon = build_icon()
    icon.save(PNG_PATH)
    write_icns(icon)

    print(f"Created {PNG_PATH}")
    print(f"Created {ICNS_PATH}")


if __name__ == "__main__":
    main()
