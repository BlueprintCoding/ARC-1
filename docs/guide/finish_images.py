"""Flatten the step drawings onto white, put the arrow layer on top, crop and
pad them to 4:3: docs/guide/build/raw/<step>.png -> docs/guide/img/<step>.png

    python docs/guide/finish_images.py
"""
import glob
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
RAW, IMG = os.path.join(HERE, "build", "raw"), os.path.join(HERE, "img")
os.makedirs(IMG, exist_ok=True)
for path in sorted(glob.glob(os.path.join(RAW, "*.png"))):
    if path.endswith("_arrows.png"):
        continue
    sid = os.path.basename(path)[:-4]
    im = Image.open(path).convert("RGBA")
    arrows = os.path.join(RAW, sid + "_arrows.png")
    if os.path.exists(arrows):
        im.alpha_composite(Image.open(arrows).convert("RGBA"))
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox() or (0, 0, *im.size)
    im = im.crop(box)
    w, h = im.size
    m = int(max(w, h) * 0.05)
    W, H = w + 2 * m, h + 2 * m
    if W / H < 4 / 3:
        W = int(H * 4 / 3)
    else:
        H = int(W * 3 / 4)
    out = Image.new("RGBA", (W, H), (255, 255, 255, 255))
    out.alpha_composite(im, ((W - w) // 2, (H - h) // 2))
    out = out.convert("RGB")
    if W > 1400:
        out = out.resize((1400, int(1400 * H / W)), Image.LANCZOS)
    out.save(os.path.join(IMG, sid + ".png"), optimize=True)
    out.save(os.path.join(IMG, sid + ".webp"), quality=88, method=6)      # what the page loads
    print(sid, out.size, os.path.getsize(os.path.join(IMG, sid + ".webp")) // 1024, "KB")
