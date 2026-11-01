"""Thrust plunger before / after page: export the pieces of plunger_viz.scad, pack them the way
the build guide does (docs/guide/build_anim.py) and write models/plunger_viz.js for index.html.

    python docs/plunger/build_plunger_viz.py [--openscad=PATH]      (or set OPENSCAD)
"""
import base64
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "guide"))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
from build_anim import pack  # noqa: E402
from check_stl import load  # noqa: E402

PIECES = ["old", "new", "tube", "roller"]
SCAD = os.path.join(HERE, "plunger_viz.scad")


def export(openscad, piece, tmp):
    out = os.path.join(tmp, piece + ".stl")
    r = subprocess.run([openscad, "-o", out, "-D", f'piece="{piece}"', SCAD], check=True, capture_output=True, text=True)
    return piece, out, r.stdout + r.stderr


def main():
    openscad = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--openscad=")),
                    os.environ.get("OPENSCAD", "openscad"))
    with tempfile.TemporaryDirectory() as tmp:
        with ThreadPoolExecutor(4) as ex:
            res = list(ex.map(lambda p: export(openscad, p, tmp), PIECES))
        meta = re.search(r'ECHO: "META ([^"]+)"', res[0][2]).group(1).split()
        keys = ["face_gap", "roller_r", "piston_len", "neck_len", "u_spring", "u_seat",
                "neck_d", "fillet", "preload", "lever_fwd"]
        lines, total = [], 0
        for p, f, _ in res:
            blob, nf = pack(load(f))
            total += len(blob)
            print(f"  {p:8s} {nf:7d} tris  {len(blob) / 1024:6.1f} KB")
            lines.append(f'"{p}":"{base64.b64encode(blob).decode()}"')
    os.makedirs(os.path.join(HERE, "models"), exist_ok=True)
    with open(os.path.join(HERE, "models", "plunger_viz.js"), "w", encoding="utf-8") as fh:
        fh.write("window.PLUNGER_META={" + ",".join(f'"{k}":{v}' for k, v in zip(keys, meta)) + "};\n")
        fh.write("window.PLUNGER_MODELS={\n" + ",\n".join(lines) + "};\n")
    print(f"plunger_viz.js: {total / 1024:.0f} KB gzipped")


if __name__ == "__main__":
    main()
