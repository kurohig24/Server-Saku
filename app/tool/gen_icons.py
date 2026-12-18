"""Generate launcher icons from the Kuro mascot.

Mengikuti `design/concepts/icon.html` (varian "Lime tile"):

- `assets/icon/launcher.png`   : 1024px, lime penuh + bingkai tinta + maskot
  (dipakai Android legacy dan iOS; iOS memotong sudutnya sendiri).
- `assets/icon/launcher_foreground.png` : foreground adaptive icon, maskot
  saja dengan ruang aman 60%.
- `android/.../ic_launcher` & iOS AppIcon dihasilkan oleh
  `dart run flutter_launcher_icons` dari dua berkas di atas.

Jalankan: python3 tool/gen_icons.py && dart run flutter_launcher_icons
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets" / "icon"

LIME = (201, 255, 74, 255)
INK = (17, 21, 34, 255)
SIZE = 1024


def mascot() -> Image.Image:
    im = Image.open(ASSETS / "cat.png").convert("RGBA")
    box = im.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
    return im.crop(box)


def scaled(im: Image.Image, width: int) -> Image.Image:
    height = round(im.height * width / im.width)
    return im.resize((width, height), Image.LANCZOS)


def drop_shadow(im: Image.Image, sigma: float, offset: tuple[int, int], alpha: int):
    """Siluet hitam yang diburamkan, dipakai sebagai bayangan maskot."""
    pad = round(sigma * 3)
    canvas = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
    silhouette = Image.new("RGBA", im.size, (0, 0, 0, 0))
    silhouette.paste((0, 0, 0, alpha), (0, 0), im.getchannel("A"))
    canvas.alpha_composite(silhouette, (pad + offset[0], pad + offset[1]))
    return canvas.filter(ImageFilter.GaussianBlur(sigma))


def launcher() -> None:
    cat = mascot()
    cat = scaled(cat, 720)
    canvas = Image.new("RGBA", (SIZE, SIZE), LIME)

    draw = ImageDraw.Draw(canvas)
    # Bingkai tinta di dalam bidang lime, mengikuti radius sudut iOS.
    draw.rounded_rectangle(
        (34, 34, SIZE - 34, SIZE - 34),
        radius=210,
        outline=INK,
        width=26,
    )

    x = (SIZE - cat.width) // 2
    y = (SIZE - cat.height) // 2 - 18
    shadow = drop_shadow(cat, sigma=34, offset=(0, 26), alpha=90)
    canvas.alpha_composite(shadow, (x - (shadow.width - cat.width) // 2,
                                    y - (shadow.height - cat.height) // 2))
    canvas.alpha_composite(cat, (x, y))

    canvas.convert("RGB").save(ASSETS / "launcher.png", optimize=True)
    print("launcher.png", canvas.size)


def foreground() -> None:
    cat = mascot()
    cat = scaled(cat, 520)
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(cat, ((SIZE - cat.width) // 2, (SIZE - cat.height) // 2))
    canvas.save(ASSETS / "launcher_foreground.png", optimize=True)
    print("launcher_foreground.png", canvas.size)


if __name__ == "__main__":
    launcher()
    foreground()
