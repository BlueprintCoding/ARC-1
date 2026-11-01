#!/usr/bin/env python3
"""Clearance between the moving lever and the v0.6 shell, through the whole
lever travel and grip twist. Faster and more informative than CGAL
intersections of big meshes: it reports the minimum gap in mm.

Needs (made by OpenSCAD; this script exports any that are missing, with
OPENSCAD=/path/to/openscad):
  build/v06/lever_arm.stl, lever_head.stl, lever_grip.stl   (cad/check_parts.scad)
  build/v06/asm_cheek_r.stl, asm_nacelle_r.stl, asm_bridge.stl  (cad/shell.scad)

Method: every surface is sampled at SPACING mm; the lever groups are turned
about the pivot axis (and the grip about its own axis) in numpy; the nearest
sample pairs within REACH mm are found with a spatial grid. A gap below the
sampling resolution (~SPACING / 2) is reported as CONTACT.

    python tools/check_clearance.py [--min-gap=1.0]
"""
import os
import re
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from check_stl import load  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BUILD = os.path.join(ROOT, "build", "v06")
SPACING = 0.8
REACH = 6.0
ANGLES = [-16, -8, 0, 10, 20, 30, 40, 45, 51]      # lever, deg (stops at -16 / 51, gate at 40)
TWISTS = [-40, 0, 40]                              # grip, deg


def params():
    txt = open(os.path.join(ROOT, "cad", "params.scad"), encoding="utf-8").read()
    def num(name):
        return float(re.search(r"\b%s\s*=\s*(-?[\d.]+)" % name, txt).group(1))
    def vec(name):
        return [float(v) for v in re.search(r"\b%s\s*=\s*\[([^\]]+)\]" % name, txt).group(1).split(",")]
    return num("piv_z"), vec("arm_top"), num("grip_z")


def ensure(name, scad, part):
    path = os.path.join(BUILD, name + ".stl")
    if not os.path.exists(path):
        exe = os.environ.get("OPENSCAD", "openscad")
        print(f"exporting {name} ...", flush=True)
        subprocess.run([exe, "-q", "-o", path, "-D", f'part="{part}"', os.path.join(ROOT, "cad", scad)], check=True)
    return load(path)


def sample(tri, spacing=SPACING, seed=1):
    """Points on every surface, about `spacing` apart: the edges at `spacing`,
    the faces at one point per spacing^2 / 2 of area (CAD meshes are full of
    long thin triangles, so subdividing each one evenly would explode)."""
    rng = np.random.default_rng(seed)
    out = [tri.reshape(-1, 3)]
    a, b = tri.reshape(-1, 3), tri[:, [1, 2, 0]].reshape(-1, 3)        # all edges
    n = np.ceil(np.linalg.norm(b - a, axis=1) / spacing).astype(int)
    t = (np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)) / np.repeat(n, n)
    out.append(np.repeat(a, n, 0) + (np.repeat(b, n, 0) - np.repeat(a, n, 0)) * t[:, None])
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
    m = np.floor(area * 2 / spacing ** 2 + rng.random(len(tri))).astype(int)
    idx = np.repeat(np.arange(len(tri)), m)
    u, v = rng.random(len(idx)), rng.random(len(idx))
    flip = u + v > 1
    u[flip], v[flip] = 1 - u[flip], 1 - v[flip]
    t3 = tri[idx]
    out.append(t3[:, 0] + (t3[:, 1] - t3[:, 0]) * u[:, None] + (t3[:, 2] - t3[:, 0]) * v[:, None])
    return np.concatenate(out)


def rot_x(p, deg, cy, cz):
    """Rotate points about the X axis through (y, z) = (cy, cz), like OpenSCAD rotate([deg, 0, 0])."""
    a = np.radians(deg)
    y, z = p[:, 1] - cy, p[:, 2] - cz
    return np.column_stack([p[:, 0], cy + y * np.cos(a) - z * np.sin(a), cz + y * np.sin(a) + z * np.cos(a)])


def min_gap(a, b, reach=REACH):
    """Smallest distance between point sets a and b, if below reach (else inf).
    A coarse pass on every 8th point first: if even that pair is > 2 reach
    apart, the fine search is skipped."""
    if len(a) > 20000 and len(b) > 20000:
        d0, _ = min_gap_fine(a[::8], b[::8], 2 * reach)
        if np.isinf(d0):
            return np.inf, None
    return min_gap_fine(a, b, reach)


def min_gap_fine(a, b, reach):
    lo = np.maximum(a.min(0), b.min(0)) - reach
    hi = np.minimum(a.max(0), b.max(0)) + reach
    if np.any(lo > hi):
        return np.inf, None
    a = a[np.all((a >= lo) & (a <= hi), 1)]
    b = b[np.all((b >= lo) & (b <= hi), 1)]
    if len(a) == 0 or len(b) == 0:
        return np.inf, None
    cell = reach
    kb = np.floor((b - lo) / cell).astype(np.int64)
    dims = kb.max(0) + 3
    code = lambda k: (k[:, 0] * dims[1] + k[:, 1]) * dims[2] + k[:, 2]
    order = np.argsort(code(kb))
    b, cb = b[order], code(kb)[order]
    ka = np.floor((a - lo) / cell).astype(np.int64)
    best, where = np.inf, None
    offs = np.array([(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1)])
    for s in range(0, len(a), 4000):
        pa, kk = a[s:s + 4000], ka[s:s + 4000]
        for o in offs:
            q = code(kk + o)
            l, r = np.searchsorted(cb, q, "left"), np.searchsorted(cb, q, "right")
            cnt = r - l
            if cnt.sum() == 0:
                continue
            ia = np.repeat(np.arange(len(pa)), cnt)
            ib = np.repeat(l, cnt) + (np.arange(cnt.sum()) - np.repeat(np.cumsum(cnt) - cnt, cnt))
            d = np.linalg.norm(pa[ia] - b[ib], axis=1)
            m = d.argmin()
            if d[m] < best:
                best, where = d[m], (pa[ia[m]] + b[ib[m]]) / 2
    return (best, where) if best < reach else (np.inf, None)


def main():
    min_ok = 1.0
    for arg in sys.argv[1:]:
        if arg.startswith("--min-gap="):
            min_ok = float(arg.split("=")[1])
    os.makedirs(BUILD, exist_ok=True)
    piv_z, arm_top, grip_z = params()
    grip_axis = (arm_top[0], piv_z + arm_top[1] + grip_z)            # grip axis (y, z) at lever angle 0

    moving = {g: sample(ensure("lever_" + g, "check_parts.scad", "lever_" + g)) for g in ("arm", "head", "grip")}
    shell = {s: sample(ensure("asm_" + s, "shell.scad", "asm_" + s)) for s in ("cheek_r", "nacelle_r", "bridge")}
    print(f"samples: lever {sum(len(v) for v in moving.values())}, shell {sum(len(v) for v in shell.values())}"
          f" (spacing {SPACING} mm, resolution ~{SPACING / 2:.1f} mm)\n")

    worst = np.inf
    rows = []
    for a in ANGLES:
        for tw in TWISTS:
            # OpenSCAD: rotate([-a, 0, 0]) about the pivot; the grip first turns rotate([tw, 0, 0]) about its axis
            g = rot_x(moving["grip"], tw, *grip_axis)
            pts = np.concatenate([moving["arm"], moving["head"], g])
            pts = rot_x(pts, -a, 0.0, piv_z)
            print(f"  lever {a:4.0f} deg, twist {tw:4.0f} deg", end="\r", flush=True)
            for s, sp in shell.items():
                d, at = min_gap(pts, sp)
                rows.append((a, tw, s, d, at))
                worst = min(worst, d)
    print(f"{'lever':>6} {'twist':>6}  {'part':10} gap")
    for a, tw, s, d, at in rows:
        flag = "" if d >= min_ok else ("  CONTACT" if d < SPACING / 2 else "  TIGHT")
        txt = "> %.0f mm" % REACH if np.isinf(d) else "%.1f mm at (%.0f, %.0f, %.0f)" % (d, *at)
        if not np.isinf(d) or s != "bridge":
            print(f"{a:6.0f} {tw:6.0f}  {s:10} {txt}{flag}")
    ok = worst >= min_ok
    print(f"\nlever vs shell, minimum gap: {'> %.0f' % REACH if np.isinf(worst) else '%.1f' % worst} mm"
          f"  ->  {'PASS' if ok else 'FAIL'} (needs >= {min_ok} mm)")

    # The shell against the still parts. Two contacts are by design and their
    # zones are left out: the cheek bolt ribs seat on the lid, and the nacelle
    # rails' magnet faces sit on the pod's outer wall.
    print("\nshell vs the mechanism (still parts):")
    still = {n: sample(ensure("mech_" + n, "sim_export.scad", n)) for n in ("pod", "pod_lid", "console", "panel")}
    designed = [((156, 42, 99), (196, 58, 101.6)), ((156, -58, 99), (196, -42, 101.6)),     # rib seats
                ((184, -63, -1), (186.6, -25, 21))]                                         # the rail's magnet face
    def keep(p):
        out = np.ones(len(p), bool)
        for lo, hi in designed:
            out &= ~np.all((p >= lo) & (p <= hi), 1)
        return p[out]
    worst_s = np.inf
    for s, sp in shell.items():
        for m, mp in still.items():
            d, at = min_gap(keep(sp), mp)
            worst_s = min(worst_s, d)
            txt = "> %.0f mm" % REACH if np.isinf(d) else "%.1f mm at (%.0f, %.0f, %.0f)" % (d, *at)
            print(f"  {s:10} vs {m:8} {txt}{'' if d >= min_ok - 0.1 else '  TIGHT'}")
    # the shell is drawn exactly CLR = 1.0 off the mechanism, so allow the
    # sampling error (well under SPACING / 2) on that bound
    ok_s = worst_s >= min_ok - 0.1
    print(f"shell vs mechanism, minimum gap: {'> %.0f' % REACH if np.isinf(worst_s) else '%.1f' % worst_s} mm"
          f"  ->  {'PASS' if ok_s else 'FAIL'} (needs >= {min_ok} mm less 0.1 sampling error; designed contacts excluded)")
    sys.exit(0 if ok and ok_s else 1)


if __name__ == "__main__":
    main()
