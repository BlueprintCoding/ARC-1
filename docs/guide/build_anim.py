#!/usr/bin/env python3
"""Build docs/guide/models/pod_anim.js for the guide's 3D step animations.

Exports every piece of anim.scad with OpenSCAD (in its assembled place), welds
and quantises each mesh to 16 bits, gzips it and writes them all into one
script, so the guide still works when opened straight from disk (file://
can't fetch() but can load a <script>).

    python docs/guide/build_anim.py [--openscad=PATH]
Mesh record (little endian): u32 nverts, u32 ntris, f32 offset[3], f32 scale[3],
i16 xyz * nverts, u16/u32 indices (u32 when nverts > 65535).
"""
import base64
import concurrent.futures as cf
import gzip
import json
import os
import struct
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
from check_stl import load  # noqa: E402

PIECES = ["pod", "bulkhead", "bulk_screws", "bearing1", "bearing2",
          "plunger_t", "plunger_b", "spring_t", "spring_b", "seat_t", "seat_b",
          "peg_t", "peg_b", "m5nut_t", "m5nut_b", "m5_t", "m5_b",
          "ring", "crank", "spacer", "washer", "arm", "bolt", "pins", "nyloc", "coupler", "cap",
          "pot", "potgrub", "click_nut", "click_screw", "click_spring", "click",
          "gate", "gate_seat", "gate_spring", "gate_pins", "gate_nut", "gate_screw", "gate_insert", "gate_insert_screws", "nut_washer", "magnets",
          # grip head (phase F)
          "head", "btn_trigger", "btn_thumb", "sleeve", "motor", "twist_pot", "retainer", "twist_springs",
          "grip", "grip_ring", "grip_collar", "grip_nozzle", "head_cover", "neckscrews",
          # console (G), join and lids (H), shell (I), mount (J)
          "console", "breadboard", "arduino", "pcf", "usb_clamp", "usb_cable",
          "panel_v05", "con_btns", "toggle", "guard", "panel_lid", "panel_screws",
          "join", "lid_r", "lid_l", "feet",
          "shell_bridge", "shell_cheek_r", "shell_cheek_l", "shell_details", "nacelle_r", "nacelle_l", "clamps"]
# a whole built side in one mesh, for the steps that join the sides to the console
SIDE = ["pod", "bulkhead", "bulk_screws", "bearing1", "bearing2", "plunger_t", "plunger_b", "spring_t", "spring_b", "seat_t", "seat_b",
        "peg_t", "peg_b", "m5nut_t", "m5nut_b", "m5_t", "m5_b", "ring", "crank", "spacer", "washer", "arm", "bolt", "pins",
        "nut_washer", "nyloc", "coupler", "pot", "potgrub", "click_nut", "click_screw", "click_spring", "click",
        "gate", "gate_seat", "gate_spring", "gate_pins", "gate_nut", "gate_screw", "gate_insert", "gate_insert_screws",
        "head", "btn_trigger", "btn_thumb", "sleeve", "twist_pot", "retainer", "twist_springs", "grip", "head_cover", "neckscrews"]
STL_DIR = os.path.join(HERE, "build", "anim")    # kept for the drawings (render_steps.py "anim:")


def export(openscad, piece, tmp):
    out = os.path.join(STL_DIR, piece + ".stl")
    subprocess.run([openscad, "-q", "-o", out, "-D", 'part="none"', "-D", f'piece="{piece}"',
                    os.path.join(HERE, "anim.scad")], check=True)
    return piece, out


def dims(openscad, tmp):
    """the DIM echoes of anim.scad -> {name: number}"""
    r = subprocess.run([openscad, "-o", os.path.join(tmp, "dims.stl"), "-D", 'part="none"', "-D", 'piece="dims"',
                        os.path.join(HERE, "anim.scad")], capture_output=True, text=True, check=True)
    out = {}
    for line in (r.stdout + r.stderr).splitlines():   # openscad.com sends ECHO to either
        if 'ECHO: "DIM ' in line:
            k, v = line.split('"')[1].split()[1:3]
            out[k] = float(v)
    return out


def pack(tri):
    v = tri.reshape(-1, 3)
    key = np.round(v, 3)
    uniq, idx = np.unique(key, axis=0, return_inverse=True)
    f = idx.reshape(-1, 3)
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    lo, hi = uniq.min(0), uniq.max(0)
    off = (lo + hi) / 2
    scale = np.maximum((hi - lo) / 65000, 1e-6)
    q = np.round((uniq - off) / scale).astype("<i2")
    it = "<u4" if len(uniq) > 65535 else "<u2"
    head = struct.pack("<II3f3f", len(uniq), len(f), *off, *scale)
    return gzip.compress(head + q.tobytes() + f.astype(it).tobytes(), 9), len(f)


def main():
    openscad = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--openscad=")),
                    os.environ.get("OPENSCAD", "openscad"))
    out_dir = os.path.join(HERE, "models")
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(STL_DIR, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        with cf.ThreadPoolExecutor(8) as ex:
            files = dict(ex.map(lambda p: export(openscad, p, tmp), PIECES))
        d = dims(openscad, tmp)
        tris = {p: load(files[p]) for p in PIECES}
        tris["side_r"] = np.concatenate([tris[p] for p in SIDE])
        tris["side_l"] = tris["side_r"][:, ::-1] * np.array([-1, 1, 1])   # mirror X, keep the faces outward
        lines, total = [], 0
        for p in PIECES + ["side_r", "side_l"]:
            blob, n = pack(tris[p])
            total += len(blob)
            print(f"  {p:14s} {n:7d} tris  {len(blob) / 1024:7.1f} KB")
            lines.append(f'"{p}":"{base64.b64encode(blob).decode()}"')
    with open(os.path.join(out_dir, "pod_anim.js"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("// generated by docs/guide/build_anim.py - do not edit\n")
        fh.write("window.PW_DIMS=" + json.dumps(d) + ";\n")
        fh.write("window.PW_MODELS={\n" + ",\n".join(lines) + "};\n")
    print(f"pod_anim.js: {total / 1024:.0f} KB gzipped")


if __name__ == "__main__":
    main()
