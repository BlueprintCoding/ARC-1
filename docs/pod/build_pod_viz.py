"""Pod v0.7 3D check page: export each piece of the right pod from the guide's anim.scad,
pack it the way the build guide does (docs/guide/build_anim.py) and write
models/pod_v07.js for index.html.

    python docs/pod/build_pod_viz.py [--openscad=PATH]      (or set OPENSCAD)
"""
import base64
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "guide"))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
from build_anim import pack  # noqa: E402
from check_stl import load  # noqa: E402

PIECES = ["pod", "bulkhead", "bulk_screws", "lid_r", "lid_nuts", "gate_insert", "gate_insert_screws", "gate", "gate_seat", "gate_spring", "gate_pins",
          "gate_nut", "gate_screw", "bearing1", "bearing2", "ring", "spacer", "crank", "washer", "arm", "cap", "bolt",
          "pins", "nut_washer", "nyloc", "coupler", "pot", "potgrub",
          "click", "click_spring", "click_screw", "click_nut",
          "plunger_t", "spring_t", "seat_t", "peg_t", "m5_t", "m5nut_t",
          "plunger_b", "spring_b", "seat_b", "peg_b", "m5_b", "m5nut_b"]


def export(openscad, piece, tmp):
    out = os.path.join(tmp, piece + ".stl")
    subprocess.run([openscad, "-q", "-o", out, "-D", 'part="none"', "-D", f'piece="{piece}"',
                    os.path.join(HERE, "..", "guide", "anim.scad")], check=True)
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
            print(f"  {p:20s} {nf:7d} tris  {len(blob) / 1024:6.1f} KB")
            lines.append(f'"{p}":"{base64.b64encode(blob).decode()}"')
    os.makedirs(os.path.join(HERE, "models"), exist_ok=True)
    with open(os.path.join(HERE, "models", "pod_v07.js"), "w", encoding="utf-8") as fh:
        fh.write("window.POD_MODELS={\n" + ",\n".join(lines) + "};\n")
    print(f"pod_v07.js: {total / 1024:.0f} KB gzipped")


if __name__ == "__main__":
    main()
