#!/usr/bin/env python3
"""Check every screw and bolt against the assembled CAD (right side).

For each fastener (head position, direction, length, from the BOM) this
renders the parts it passes through, in place, intersected with thin probe
needles along the screw, and reports what the screw really meets:

  * path    material ON the screw axis between head and tip: a hole that
            is blind or too short (the grip-head cross bolt, 2026-10-19)
  * stack   material just outside the hole along the screw, per part:
            what the screw clamps, where it threads, where a nut sits
  * head    material where the head must be (around and above the seat):
            a head that can't seat, or a part that hits it
  * tip     where the tip ends: in the air, in a nut, in a pilot, or in
            something it must not reach
  * sweep   for screws that move with the lever, the static parts are
            checked at several lever angles

    python tools/fastener_check.py            all
    python tools/fastener_check.py pivot gate  only names containing these

Needs OpenSCAD (OPENSCAD env var or the path in podwheel-build-tools).
"""
import os
import re
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_stl import load  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OPENSCAD = os.environ.get("OPENSCAD", "openscad")   # OpenSCAD on the PATH, or set OPENSCAD

HEAD = "translate([arm_cx, arm_top[0], piv_z + arm_top[1]])"   # grip head frame -> world
PARTS = {
    "pod": "pod()",
    "lid": "pod_lid()",
    "console": "console()",
    "panel": "panel()",
    "arm": "arm()",
    "coupler": "coupler()",
    "cap": "translate([arm_x0 + arm_t - 2, 0, piv_z]) rotate([0, 90, 0]) cap()",
    "crank": "crank()",
    "head": HEAD + " head()",
    "cover": HEAD + " head_cover()",
    "grip": HEAD + " translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) rotate([0, 0, 90]) grip()",
    "hub": HEAD + " translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) rotate([0, 0, 90])"
                  " translate([0, 0, axle_len - 0.9 + retainer_t + 5.4]) pot_hub()",
    "click": "translate([click_x, 0, click_z]) click_legs()",
    "usbbase": "usb_base()",
    "usbcap": "usb_cap()",
    "gate": "gate_insert()",
    "bulkhead": "bulkhead()",
    "gateclick": "translate([0, 0, piv_z]) rotate([gate_phi, 0, 0]) translate([gate_x, gp_base, 0]) rotate([90, 0, 0]) click()",
}
MOVING = {"arm", "coupler", "cap", "crank", "head", "cover", "grip", "hub"}     # turn with the lever
ANGLES = [-15, 0, 25, 50]                    # lever angles for the sweep

# name, head seat point, direction (head -> tip), length, hole radius, [head d, head h], parts, moves,
# nut: (t where it starts, thickness, across flats) or None. Hex heads and nuts use the flats. A grub screw has head [0, 0].
F = [
    ("pivot M8x80", "[arm_x0 + arm_t - 5.5, 0, piv_z]", "[-1, 0, 0]", 80, 4.1, [13, 5.3],
     ["arm", "pod", "bulkhead", "coupler", "crank", "cap"], True, (60.7, 8, 13)),   # nyloc at coupler_nut_x 130.4, on a washer
    ("drive pin M4x35 #1", "[arm_x0 + 13, drive_r * cos(drive_angles[0]), piv_z + drive_r * sin(drive_angles[0])]",
     "[-1, 0, 0]", 35, 2.2, [7, 4], ["arm", "pod", "crank", "cap"], True, None),   # slides through the crank: no thread, no nut (v0.7)
    ("drive pin M4x35 #2", "[arm_x0 + 13, drive_r * cos(drive_angles[1]), piv_z + drive_r * sin(drive_angles[1])]",
     "[-1, 0, 0]", 35, 2.2, [7, 4], ["arm", "pod", "crank", "cap"], True, None),   # slides through the crank: no thread, no nut (v0.7)
    ("crank roller axle M3x16", "[tube_x - roller_w / 2, 0, tube_z]", "[1, 0, 0]", 16, 1.3, [5.5, 3],
     ["crank", "pod"], True, None),
    ("grip neck screw M3x12 back", "[arm_cx, arm_top[0] - neck_scr_seat[0], piv_z + arm_top[1] + neck_scr_z]", "[0, 1, 0]", 12, 1.3,
     [5.5, 3], ["head", "arm"], True, None),
    ("grip neck screw M3x12 front", "[arm_cx, arm_top[0] + neck_scr_seat[1], piv_z + arm_top[1] + neck_scr_z]", "[0, -1, 0]", 12, 1.3,
     [5.5, 3], ["head", "arm"], True, None),
    ("head cap M3x10 @35", "let(p = cap_scr(35)) [arm_cx + head_x0 + 3, arm_top[0] + p[0], piv_z + arm_top[1] + p[1]]",
     "[1, 0, 0]", 10, 1.3, [5.5, 3], ["head", "cover"], True, None),
    ("head cap M3x10 @145", "let(p = cap_scr(145)) [arm_cx + head_x0 + 3, arm_top[0] + p[0], piv_z + arm_top[1] + p[1]]",
     "[1, 0, 0]", 10, 1.3, [5.5, 3], ["head", "cover"], True, None),
    ("head cap M3x10 @215", "let(p = cap_scr(215)) [arm_cx + head_x0 + 3, arm_top[0] + p[0], piv_z + arm_top[1] + p[1]]",
     "[1, 0, 0]", 10, 1.3, [5.5, 3], ["head", "cover"], True, None),
    ("head cap M3x10 @325", "let(p = cap_scr(325)) [arm_cx + head_x0 + 3, arm_top[0] + p[0], piv_z + arm_top[1] + p[1]]",
     "[1, 0, 0]", 10, 1.3, [5.5, 3], ["head", "cover"], True, None),
    ("grip pot hub grub M3x3", "[arm_cx + head_x1 + 0.5 + axle_len - 0.9 + retainer_t + 5.4 + hub_grub_z(), arm_top[0] + pot_shaft_d / 2 + 3,"
     " piv_z + arm_top[1] + grip_z]", "[0, -1, 0]", 3, 1.3, [0, 0], ["hub", "grip"], True, None),
    ("joint M4x12 low", "[con_x - con_wall, -45, 18]", "[1, 0, 0]", 12, 2.2, [7, 4], ["console", "pod"], False, (7, 3.2, 7.2)),
    ("joint M4x12 high", "[con_x - con_wall, 45, 60]", "[1, 0, 0]", 12, 2.2, [7, 4], ["console", "pod"], False, (7, 3.2, 7.2)),
    ("thrust preload M5x25", "[tube_x, -pod_y / 2, tube_z]", "[0, 1, 0]", 25, 2.7, [8.5, 5], ["pod"], False,
     (9.0, 4.0, 8.1)),   # nut trap follows u_cap: 7.5 for the Tevema spring (36 free, 5.5 preload)
    ("brake preload M5x35", "[tube_x, pod_y / 2, tube_z]", "[0, -1, 0]", 35, 2.7, [8.5, 5], ["pod"], False, (18.0, 4.0, 8.1)),   # 17.1 for the Tevema spring (34.4 free, 5.5 preload)
    ("idle click M4x12", "[click_x, 0, 6.5]", "[0, 0, 1]", 12, 2.2, [7, 4], ["pod", "coupler", "click"], False, (2.1, 3.2, 7.2)),
    ("gate preload M4x12", "gw([gate_x, gp_end, 0])", "gd([0, -1, 0])", 12, 2.2, [7, 4], ["gate", "pod", "arm", "gateclick"], False,
     (2.1, 3.2, 7.2)),
    ("gate stop pin M3x16 upper", "gw([gate_x + 8.2, gp_base - 10.5, gate_pin_z[1]])", "[-1, 0, 0]", 16, 1.3, [5.5, 3],
     ["gate", "pod", "arm", "gateclick"], False, None),
    ("gate stop pin M3x16 lower", "gw([gate_x + 8.2, gp_base - 10.5, gate_pin_z[0]])", "[-1, 0, 0]", 16, 1.3, [5.5, 3],
     ["gate", "pod", "arm", "gateclick"], False, None),
    ("click roller axle M3x10", "[click_x - 5.5, 0, click_z + 13]", "[1, 0, 0]", 10, 1.3, [5.5, 3], ["click", "pod", "coupler"],
     False, None),
    ("click roller axle M3x10, dipped", "[click_x - 5.5, 0, click_z + 13 - 1.6]", "[1, 0, 0]", 10, 1.3, [5.5, 3], ["pod", "coupler"],
     False, None),
    ("gate roller axle M3x10", "gw([gate_x + 5.5, gp_base - 13, 0])", "[-1, 0, 0]", 10, 1.3, [5.5, 3], ["gateclick", "gate", "pod", "arm"],
     False, None),
    ("gate roller axle M3x10, pushed out", "gw([gate_x + 5.5, gp_base - 13 + gate_top - gate_r_stop, 0])", "[-1, 0, 0]", 10, 1.3,
     [5.5, 3], ["gate", "pod", "arm"], False, None),
    ("bulkhead M3x10 front", "[bulk_scr[1][0], bulk_scr[1][1], 3]", "[0, 0, 1]", 10, 1.3, [5.5, 3],
     ["pod", "bulkhead"], False, (5.5, 2.4, 5.5)),   # nut at bulk_nut_z 8.5
    ("bulkhead M3x10 back", "[bulk_scr[0][0], bulk_scr[0][1], 3]", "[0, 0, 1]", 10, 1.3, [5.5, 3],
     ["pod", "bulkhead"], False, (5.5, 2.4, 5.5)),   # nut at bulk_nut_z 8.5
    ("gate insert M3x16 upper", "gw([pod_x1 + gi_ear[0], gi_scr[1][0], gi_scr[1][1]])", "[-1, 0, 0]", 16, 1.3, [5.5, 3],
     ["gate", "pod", "arm"], False, None),
    ("gate insert M3x16 lower", "gw([pod_x1 + gi_ear[0], gi_scr[0][0], gi_scr[0][1]])", "[-1, 0, 0]", 16, 1.3, [5.5, 3],
     ["gate", "pod", "arm"], False, None),
    # 2026-10-26: into captive nuts in wall blocks (were threaded into 88 mm free-standing columns)
    ("lid screw M3x12 inboard front", "[88, 75, pod_lid_z + 4]", "[0, 0, -1]", 12, 1.7, [5.5, 3], ["lid", "pod"], False, (7.0, 2.4, 5.5)),
    ("lid screw M3x12 inboard back", "[88, -75, pod_lid_z + 4]", "[0, 0, -1]", 12, 1.7, [5.5, 3], ["lid", "pod"], False, (7.0, 2.4, 5.5)),
    ("lid screw M3x12 outboard front", "[176, 50, pod_lid_z + 4]", "[0, 0, -1]", 12, 1.7, [5.5, 3], ["lid", "pod"], False, (7.0, 2.4, 5.5)),
    ("lid screw M3x12 outboard back", "[176, -50, pod_lid_z + 4]", "[0, 0, -1]", 12, 1.7, [5.5, 3], ["lid", "pod"], False, (7.0, 2.4, 5.5)),
    # 2026-10-24: into a captive nut in a wall block (was threaded into a tall PETG column, which snapped)
    ("panel screw M3x10 front", "[-66, pworld([-66, 16])[1], pworld([-66, 16])[2] + panel_t / cos(theta) - 3.4 * tan(theta)]",
     "[0, 0, -1]", 10, 1.7, [5.5, 3], ["panel", "console"], False, (5.1, 2.4, 5.5)),
    ("panel screw M3x10 rear", "[66, pworld([66, L - 12])[1], pworld([66, L - 12])[2] + panel_t / cos(theta) - 3.4 * tan(theta)]",
     "[0, 0, -1]", 10, 1.7, [5.5, 3], ["panel", "console"], False, (5.1, 2.4, 5.5)),
    ("USB clamp M3x10 left", "[usb_scr[0][0], usb_scr[0][1], usb_z + usb_cap_t]", "[0, 0, -1]", 10, 1.7, [5.5, 3],
     ["usbcap", "usbbase", "console"], False, None),
    ("USB clamp M3x10 right", "[usb_scr[1][0], usb_scr[1][1], usb_z + usb_cap_t]", "[0, 0, -1]", 10, 1.7, [5.5, 3],
     ["usbcap", "usbbase", "console"], False, None),
]

PRE = """
include <{root}/cad/params.scad>
include <{root}/cad/spring.scad>
include <{root}/cad/arm.scad>
include <{root}/cad/grip.scad>
include <{root}/cad/body.scad>
part = "none";
click_z = piv_z - coupler_disc_d / 2 + 1.6 - 5 - 13;   // roller seated in the V-notch at idle (click_notch 5.2: on both flanks, 1.6 up)
function gw(p) = [p[0], 0, piv_z] + [0, p[1] * cos(gate_phi) - p[2] * sin(gate_phi), p[1] * sin(gate_phi) + p[2] * cos(gate_phi)];
function gd(v) = gw(v) - [0, 0, piv_z];
function rx(v, a) = [v[0], v[1] * cos(a) - (v[2] - piv_z) * sin(a), v[1] * sin(a) + (v[2] - piv_z) * cos(a) + piv_z];
function rd(v, a) = [v[0], v[1] * cos(a) - v[2] * sin(a), v[1] * sin(a) + v[2] * cos(a)];
module needle(p, u, off, t0, t1) {{
  hull() {{ translate(p + off + u * t0) cube(0.3, center = true); translate(p + off + u * t1) cube(0.3, center = true); }}
}}
"""


def scad(body, out):
    with tempfile.NamedTemporaryFile("w", suffix=".scad", delete=False, dir=SCR) as f:
        f.write(PRE.format(root=ROOT.replace("\\", "/")) + body)
    r = subprocess.run([OPENSCAD, "-o", out, f.name], capture_output=True, text=True, timeout=1800)
    os.remove(f.name)
    return r.stdout + r.stderr


def numbers():
    """evaluate every fastener's point and direction in OpenSCAD"""
    lines = "".join(f'echo(str("F{i}=", {p}, "|", {u}));\n' for i, (_, p, u, *_r) in enumerate(F))
    err = scad(lines + "cube(1);", os.path.join(SCR, "n.stl"))
    out = {}
    for i, a, b in re.findall(r'ECHO: "F(\d+)=\[([^\]]+)\]\|\[([^\]]+)\]"', err):
        out[int(i)] = (np.array(list(map(float, a.split(",")))), np.array(list(map(float, b.split(",")))))
    return out


def perp(u):
    a = np.cross(u, [0, 0, 1] if abs(u[2]) < 0.9 else [1, 0, 0])
    a /= np.linalg.norm(a)
    return a, np.cross(u, a)


def probes(i, num):
    """(label, offset vector, t0, t1) needles for fastener i"""
    _, _, _, L, r, (hd, hh), _, _, nut = F[i]
    p, u = num[i]
    a, b = perp(u)
    out = [("axis", np.zeros(3), -hh - 3, L + 15)]
    for k, v in enumerate((a, b, -a, -b)):
        w = (v + np.cross(u, v)) / np.sqrt(2)          # head needles 45 deg off the wall needles
        out.append((f"wall{k}", v * (r + 0.6), -hh - 3, L + 15))
        if hd:
            out.append((f"head{k}", w * (hd / 2 - 0.4), -hh, -0.3))
        if nut:
            out.append((f"nut{k}", w * (nut[2] / 2 - 0.6), nut[0] + 0.2, nut[0] + nut[1] - 0.2))
    return p, u, out


def vec(v):
    return "[" + ",".join(f"{x:.4f}" for x in v) + "]"


def segments(stl, needles, ranges):
    """material intervals along each needle: {(fastener, label): [(t0, t1), ...]}"""
    if not os.path.exists(stl) or os.path.getsize(stl) < 100:
        return {}
    tri = load(stl)
    cen = tri.mean(1)
    res = {}
    for key, p, u, off in needles:
        q = p + off
        d = cen - q
        t = d @ u
        dist = np.linalg.norm(d - np.outer(t, u), axis=1)
        sel = dist < 0.4
        if not sel.any():
            continue
        tt = (tri[sel] - q) @ u                         # each triangle covers [min t, max t]
        t0, t1 = ranges[key]
        tt = tt[(tt.min(1) >= t0 - 0.3) & (tt.max(1) <= t1 + 0.3)]
        res[key] = [(a, b) for a, b in merge(list(zip(tt.min(1), tt.max(1)))) if b - a > 0.05]
    return res


def run(sel):
    num = numbers()
    todo = [i for i in range(len(F)) if not sel or any(s.lower() in F[i][0].lower() for s in sel)]
    report = {i: {} for i in todo}
    jobs = {}
    for i in todo:
        name, _, _, L, r, hdh, parts, moves, nut = F[i]
        p, u, pr = probes(i, num)
        for part in parts:
            angs = ANGLES if moves != (part in MOVING) else [0]
            for ang in angs:
                a = ang if moves else -ang          # the screw relative to the part
                pp, uu = (rot(p, a), rotd(u, a)) if ang else (p, u)
                for lab, off, t0, t1 in pr:
                    o = rotd(off, a) if ang else off
                    jobs.setdefault(part, []).append(((i, part, ang, lab), pp, uu, o, t0, t1))
    for part, js in jobs.items():
        body = f"intersection() {{ {PARTS[part]}; union() {{\n" + "".join(
            f"  needle({vec(p)}, {vec(u)}, {vec(o)}, {t0}, {t1});\n" for _, p, u, o, t0, t1 in js) + "} }\n"
        stl = os.path.join(SCR, part + ".stl")
        if os.path.exists(stl):
            os.remove(stl)
        print(f"  rendering {part} ({len(js)} needles)...", flush=True)
        scad(body, stl)
        seg = segments(stl, [(k, p, u, o) for k, p, u, o, _, _ in js], {k: (t0, t1) for k, _, _, _, t0, t1 in js})
        for k, v in seg.items():
            report[k[0]].setdefault((k[1], k[2]), {})[k[3]] = v
    for i in todo:
        name, _, _, L, r, (hd, hh), parts, moves, nut = F[i]
        print(f"\n== {name}  (L {L}" + (f", head {hd} x {hh}" if hd else "") +
              (f", nut at {nut[0]} .. {nut[0] + nut[1]:.1f}" if nut else "") + ")")
        for (part, ang), labs in sorted(report[i].items()):
            tag = f"{part}" + (f" @ {ang:+d} deg" if ang else "")
            axis = [s for s in labs.get("axis", []) if s[1] > 0.2 and s[0] < L - 0.2]
            walls = [labs.get(f"wall{k}", []) for k in range(4)]
            heads = [s for k in range(4) for s in labs.get(f"head{k}", [])]
            wall = merge([s for w in walls for s in w])
            print(f"   {tag:16s} material along the screw: {fmt(wall)}")
            if VERBOSE:
                for k in range(4):
                    print(f"   {'':16s}   needle {k}: {fmt(walls[k])}")
            if axis:
                print(f"   {'':16s} !! ON THE AXIS (blocks the screw): {fmt(axis)}")
            if heads:
                print(f"   {'':16s} !! where the head goes: {fmt(merge(heads))}")
            nuts = [s for k in range(4) for s in labs.get(f"nut{k}", [])]
            if nuts:
                print(f"   {'':16s} !! where the nut goes: {fmt(merge(nuts))}")


def rot(v, ang):
    a = np.radians(-ang)
    return np.array([v[0], v[1] * np.cos(a) - (v[2] - 60) * np.sin(a), v[1] * np.sin(a) + (v[2] - 60) * np.cos(a) + 60])


def rotd(v, ang):
    a = np.radians(-ang)
    return np.array([v[0], v[1] * np.cos(a) - v[2] * np.sin(a), v[1] * np.sin(a) + v[2] * np.cos(a)])


def merge(iv):
    iv = sorted(iv)
    out = []
    for a, b in iv:
        if out and a <= out[-1][1] + 0.05:
            out[-1] = (out[-1][0], max(out[-1][1], b))
        else:
            out.append((a, b))
    return out


def fmt(iv):
    return "  ".join(f"[{a:.1f} .. {b:.1f}]" for a, b in iv) or "none"


VERBOSE = "-v" in sys.argv
if __name__ == "__main__":
    SCR = tempfile.mkdtemp(prefix="fastener_")
    run([a for a in sys.argv[1:] if a != "-v"])
