#!/usr/bin/env python3
"""Make an upload-ready package for a 3D-printing service from stl/.

Writes build/print_order/:
  <material>_<colour>/<part>.stl   one folder per material + colour (one
                                   configurator line, or one print batch, each)
  print_order.csv                  part, qty, material, colour, walls, infill,
                                   orientation, size, volume
  README.md                        the same, as a table, plus the notes a
                                   printing service needs
and a zip of it all: build/PodWheel_v06_print_order.zip

    python tools/print_order.py          the full v0.6 controller (with the shell)
    python tools/print_order.py --proto  the first prototype: the working mechanism with the
                                         button panel and the ARM toggle, no shell, in two
                                         materials (grey PETG, black TPU grips)
                                         -> build/PodWheel_proto_print_order.zip
(run tools/export_stl.sh first)
"""
import csv
import os
import shutil
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from check_stl import load  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "build", "print_order")

# part, qty, material, colour, walls, infill %, orientation / note
PARTS = [
    # mechanism: PETG, it carries the loads
    ("pod_right", 1, "PETG", "grey", 5, 30, "as exported (upright, open top); 100 % infill around the drive-pin slots if you can"),
    ("pod_left", 1, "PETG", "grey", 5, 30, "as exported; 100 % infill around the drive-pin slots if you can"),
    ("pod_lid_right", 1, "PETG", "grey", 3, 20, "as exported (upside down)"),
    ("pod_lid_left", 1, "PETG", "grey", 3, 20, "as exported (upside down)"),
    ("arm_right", 1, "PETG", "sand/bone", 5, 40, "flat, as exported: takes the lever load"),
    ("arm_left", 1, "PETG", "sand/bone", 5, 40, "flat, as exported: takes the lever load"),
    ("coupler_right", 1, "PETG", "grey", 4, 40, "disc down; it stands on a 1 mm hub, so turn on support (on build plate only) for the disc"),
    ("coupler_left", 1, "PETG", "grey", 4, 40, "disc down; support on build plate only, under the disc"),
    ("crank_right", 1, "PETG", "grey", 5, 100, "flat; 100 % (it takes the spring force through the pin holes)"),
    ("crank_left", 1, "PETG", "grey", 5, 100, "flat; 100 %"),
    ("spacer_x2", 2, "PETG", "grey", 3, 40, ""),
    ("plunger_thrust_x2", 2, "PETG", "grey", 4, 40, "standing on its head (round piston)"),
    ("plunger_brake_x2", 2, "PETG", "grey", 4, 40, "standing on its head (round piston)"),
    ("spring_seat_x8", 8, "PETG", "grey", 3, 40, ""),
    ("click_legs_x4", 4, "PETG", "grey", 4, 40, "legs down"),
    ("grip_head_right", 1, "PETG", "grey", 4, 30, "inboard face down, axle up; tree support on build plate only"),
    ("grip_head_left", 1, "PETG", "grey", 4, 30, "inboard face down, axle up; tree support on build plate only"),
    ("grip_retainer_x2", 2, "PETG", "grey", 3, 40, ""),
    ("motor_sleeve_x2", 2, "PETG", "grey", 3, 20, ""),
    ("console", 1, "PETG", "grey", 3, 20, "as exported"),
    ("grip_right", 1, "TPU 95A", "black", 3, 20, "closed end on the bed"),
    ("grip_left", 1, "TPU 95A", "black", 3, 20, "closed end on the bed"),
    # trim and the v0.6 shell: PLA, cosmetic
    ("console_lid", 1, "PLA", "grey", 3, 20, "flat"),
    ("arm_cap_x2", 2, "PLA", "silver", 3, 20, ""),
    ("grip_head_cover_right", 1, "PLA", "silver", 3, 20, ""),
    ("grip_head_cover_left", 1, "PLA", "silver", 3, 20, ""),
    ("shell_bridge", 1, "PLA", "blue", 3, 10, "roof down, as exported; 208 x 218 x 140 mm"),
    ("shell_cheek_right", 1, "PLA", "blue", 3, 10, "standing on its seam face, as exported; brim"),
    ("shell_cheek_left", 1, "PLA", "blue", 3, 10, "standing on its seam face, as exported; brim"),
    ("shell_nacelle_right", 1, "PLA", "blue", 3, 8, "on its base; solid model, print with sparse infill"),
    ("shell_nacelle_left", 1, "PLA", "blue", 3, 8, "on its base; solid model, print with sparse infill"),
    ("shell_roof_plate", 1, "PLA", "grey", 3, 20, "flat"),
    ("shell_bezel", 1, "PLA", "silver", 3, 20, "flat"),
    ("shell_screen_insert", 1, "PLA", "black", 3, 20, "face down (the engraving is on the bed side)"),
    ("shell_arm_guard", 1, "PLA", "red", 3, 30, "on its back"),
    ("shell_surround_sq_x5", 1, "PLA", "red", 3, 20, "flat"),
    ("shell_surround_sq_x5", 4, "PLA", "orange", 3, 20, "flat"),
    ("shell_surround_rd_x2", 2, "PLA", "light blue", 3, 20, "flat"),
    ("shell_knob_x2", 2, "PLA", "black", 3, 20, "flat"),
    ("shell_link_x4", 4, "PLA", "grey", 3, 40, "flat"),
    ("grip_ring_x2", 2, "PLA", "red", 3, 20, "flat"),
    ("grip_collar_x2", 2, "PLA", "silver", 3, 20, "flat"),
    ("grip_nozzle_x2", 2, "PLA", "silver", 3, 20, "upright"),
]

# The first prototype: the light build (docs/PROTOTYPE.md). One PETG colour keeps the
# service cheap; the colours and the shell come with the next print.
PROTO_PARTS = [p for p in PARTS if p[2] in ("PETG", "TPU 95A")] + [
    ("console_panel", 1, "PETG", "grey", 3, 20, "flat, as exported; the labels are engraved on top"),
    ("grip_head_cover_right", 1, "PETG", "grey", 3, 20, ""),
    ("grip_head_cover_left", 1, "PETG", "grey", 3, 20, ""),
    ("shell_arm_guard", 1, "PETG", "grey", 3, 30, "on its back (the ARM toggle's guard)"),
]
PROTO_PARTS = [(n, q, m, "grey" if m == "PETG" else c, w, i, o) for n, q, m, c, w, i, o in PROTO_PARTS]

NOTES = """\
## Notes for the printing service

- Every STL is already in its print orientation: please print as oriented.
  **No part needs supports.**
- 0.2 mm layers, 0.4 mm nozzle. Walls and infill per part are in the table;
  where a part says 100 %, it carries spring loads through its holes.
- **Dimensional accuracy matters** on the bearing seats (22 mm, in the pods),
  the 8 mm bolt bores and the 6 mm pot-shaft holes: please no extra XY hole
  or shrink compensation beyond your calibrated defaults.
- The two `shell_nacelle_*` are solid models: they are cosmetic, print them with
  sparse infill (8 %) and 3 walls.
- `shell_bridge` is 208 x 218 x 140 mm and needs a bed of at least 220 x 220 mm.
- The `*_xN` files are one copy of a part: print N of them (the `qty` column).
  `shell_surround_sq_x5` is needed in two colours (1 red, 4 orange).
"""


def main():
    global OUT
    proto = "--proto" in sys.argv
    parts = PROTO_PARTS if proto else PARTS
    tag = "proto" if proto else "v06"
    OUT = os.path.join(ROOT, "build", "print_order_proto" if proto else "print_order")
    stl = os.path.join(ROOT, "stl")
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    rows = []
    for part, qty, mat, col, walls, infill, note in parts:
        src = os.path.join(stl, part + ".stl")
        if not os.path.exists(src):
            sys.exit(f"missing {src}: run tools/export_stl.sh first")
        folder = f"{mat.split()[0]}_{col.replace('/', '-').replace(' ', '-')}"
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
        shutil.copy(src, os.path.join(OUT, folder, part + ".stl"))
        t = load(src)
        a, b, c = t[:, 0], t[:, 1], t[:, 2]
        vol = np.einsum("ij,ij->i", a, np.cross(b, c)).sum() / 6 / 1000
        size = np.ptp(t.reshape(-1, 3), 0)
        rows.append({"file": f"{folder}/{part}.stl", "qty": qty, "material": mat, "colour": col, "walls": walls,
                     "infill_%": infill, "orientation_note": note,
                     "size_mm": " x ".join(f"{s:.0f}" for s in size), "solid_volume_cm3_each": round(vol, 1)})
    with open(os.path.join(OUT, "print_order.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    pieces = sum(r["qty"] for r in rows)
    by = {}
    for r in rows:
        k = (r["material"], r["colour"])
        by[k] = by.get(k, 0) + r["qty"] * r["solid_volume_cm3_each"]
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8") as f:
        title = "first prototype (the mechanism with the button panel, no shell)" if proto else "v0.6"
        f.write(f"# PodWheel {title}: print order\n\n{pieces} pieces in {len(by)} material / colour groups.\n\n")
        f.write("| File | Qty | Material | Colour | Walls | Infill | Size (mm) | Note |\n|---|---|---|---|---|---|---|---|\n")
        for r in rows:
            f.write(f"| `{r['file']}` | {r['qty']} | {r['material']} | {r['colour']} | {r['walls']} | {r['infill_%']} % | {r['size_mm']} | {r['orientation_note']} |\n")
        f.write("\n| Material | Colour | Solid volume (cm³, all copies) |\n|---|---|---|\n")
        for (m, c), v in sorted(by.items()):
            f.write(f"| {m} | {c} | {v:.0f} |\n")
        f.write("\n" + NOTES)
    z = shutil.make_archive(os.path.join(ROOT, "build", f"PodWheel_{tag}_print_order"), "zip", OUT)
    print(f"{pieces} pieces, {len(by)} groups -> {OUT}\n{z}")
    for (m, c), v in sorted(by.items()):
        print(f"  {m:8s} {c:11s} {v:7.0f} cm3 solid")


if __name__ == "__main__":
    main()
