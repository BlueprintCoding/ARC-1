"""Console v0.8 3D check page: export each piece of console_anim.scad, pack it the way the build
guide does (docs/guide/build_anim.py) and write models/console_anim.js for index.html.

    python docs/console/build_console_viz.py [--openscad=PATH]      (or set OPENSCAD)
"""
import os
import subprocess
import sys
import tempfile
import base64
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "guide"))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
from build_anim import pack  # noqa: E402
from check_stl import load  # noqa: E402

PIECES = ["console", "panel", "screws", "nuts_r", "nuts_l"]


def export(openscad, piece, tmp):
    out = os.path.join(tmp, piece + ".stl")
    subprocess.run([openscad, "-q", "-o", out, "-D", f'piece="{piece}"', os.path.join(HERE, "console_anim.scad")], check=True)
    return piece, out


def main():
    openscad = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--openscad=")),
                    os.environ.get("OPENSCAD", "openscad"))
    with tempfile.TemporaryDirectory() as tmp:
        with ThreadPoolExecutor(6) as ex:
            files = dict(ex.map(lambda p: export(openscad, p, tmp), PIECES))
        lines, total = [], 0
        for p in PIECES:
            blob, nf = pack(load(files[p]))
            total += len(blob)
            print(f"  {p:12s} {nf:7d} tris  {len(blob) / 1024:6.1f} KB")
            lines.append(f'"{p}":"{base64.b64encode(blob).decode()}"')
    os.makedirs(os.path.join(HERE, "models"), exist_ok=True)
    with open(os.path.join(HERE, "models", "console_anim.js"), "w", encoding="utf-8") as fh:
        fh.write("window.GRIP_MODELS={\n" + ",\n".join(lines) + "};\n")
    print(f"console_anim.js: {total / 1024:.0f} KB gzipped")


if __name__ == "__main__":
    main()
