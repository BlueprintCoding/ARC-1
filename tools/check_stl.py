#!/usr/bin/env python3
"""Check every STL in stl/ (or the folder given) before printing.

For each mesh:
  * size        fits the print volume (default 220 x 220 x 250 mm, X/Y may swap)
  * base        a flat, downward-facing area at the lowest z to print on
                (>= 20 mm2); slicers drop the part to the bed, so z = 0 isn't needed
  * watertight  every edge is shared by exactly two triangles, in opposite
                directions (closed, consistently oriented, 2-manifold)
  * volume      signed volume is positive (normals point outwards)
  * overhang    (report only) area facing down at more than 45 deg from
                vertical, above the first layer: what a slicer would want to
                support. Hole roofs and short bridges show up here too.
  * hanging     (warning) overhang regions with an edge over nothing: the
                wall next to them rises from that edge, so its first lines are
                laid in the air (a step outwards, a lip, a disc on a narrower
                boss). Listed with where and how high: give the part support or
                change the shape. Pocket roofs and bridges are not counted.
                (The arm's bed-face step did this on the first print, 2026-10-18.)
  * thin skin   (warning) solid spans under 0.6 mm thick along X, Y or Z
                in patches at least 2 mm wide and 4 mm2: a slicer drops or tears them
                (a cut ending just under a face). Sharp edges (down to ~30 deg)
                are thin only in a narrow band and are left out.
                (The pod's wire slot touched the rim: torn 0 mm skin, 2026-10-19.)
  * bodies      a piece not joined to the rest fails if it starts above the
                bed (printed in the air) and warns if it stands on the bed.
                A sealed void (a closed hollow inside the solid) is listed only.
                Files named *_xN.stl hold N copies and may be separate.
                (The plate-16 gate coupon cut off half a lid boss, 2026-10-21.)
  * handed      a part printed as identical copies (*_xN.stl) must have a mirror
                plane, or the left side needs its own mirrored file
                (*_right / *_left). (Plate 14 printed two right grip caps, 2026-10-21.)

    python tools/check_stl.py [folder] [--bed=220,220,250]
Exit code 1 if any mesh fails.
"""
import glob
import os
import re
import struct
import sys
from collections import Counter

import numpy as np

# thin skins that are understood and harmless: (file name prefix, why). They are
# listed as "known" instead of raising the warning.
KNOWN_SKINS = [
    ("grip_head_cover", "bottom tip of the v0.7 cap, where the 45 deg chamfer meets the flat inner face: a 0.2 mm feather edge, cosmetic"),
]


def load(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:5] == b"solid" and b"facet" in data[:400]:
        v = [list(map(float, l.split()[1:4])) for l in data.decode(errors="ignore").splitlines()
             if l.strip().startswith("vertex")]
        return np.array(v, dtype=np.float64).reshape(-1, 3, 3)
    n = struct.unpack("<I", data[80:84])[0]
    rec = np.frombuffer(data, dtype=np.dtype([("n", "<3f4"), ("v", "<9f4"), ("a", "<u2")]), count=n, offset=84)
    return rec["v"].astype(np.float64).reshape(-1, 3, 3)


def overhang_regions(tri, over, area, z_bed, min_hang=10):
    """Connected groups of overhang faces with a hanging edge: a border where
    the wall next to the region rises from it, so that edge has nothing under
    it (a step outwards, a lip, a disc over a narrower boss). Pocket roofs and
    bridges are bordered by walls going down and are left out.
    Returns (mm2, hanging edge mm, z0, z1, xy box), largest hang first."""
    idx = np.where(over)[0]
    _, vid = np.unique(np.round(tri.reshape(-1, 3), 4), axis=0, return_inverse=True)
    vid = vid.reshape(-1, 3)
    edges = {}
    for i, (a, b, c) in enumerate(vid):
        for e in ((a, b), (b, c), (c, a)):
            edges.setdefault(frozenset(e), []).append(i)
    parent = {i: i for i in idx}

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    owner = {}
    for i in idx:
        for v in vid[i]:
            if v in owner:
                parent[root(i)] = root(owner[v])
            else:
                owner[v] = i
    groups = {}
    for i in idx:
        groups.setdefault(root(i), []).append(i)
    zmin, zmax = tri[:, :, 2].min(1), tri[:, :, 2].max(1)
    out = []
    for g in groups.values():
        gs, hang = set(g), 0.0
        for i in g:
            for k in range(3):
                p, q = tri[i, k], tri[i, (k + 1) % 3]
                for j in edges[frozenset((vid[i, k], vid[i, (k + 1) % 3]))]:
                    if j not in gs and zmin[j] >= min(p[2], q[2]) - 0.05 and zmax[j] > max(p[2], q[2]) + 0.05:
                        hang += np.linalg.norm(q - p)
                        break
        if hang < min_hang:
            continue
        pts = tri[g].reshape(-1, 3)
        mn, mx = pts.min(0), pts.max(0)
        out.append((area[g].sum(), hang, mn[2] - z_bed, mx[2] - z_bed, (mn[0], mx[0], mn[1], mx[1])))
    return sorted(out, key=lambda r: -r[1])


def hanging(path):
    """overhang regions with an edge over nothing (see overhang_regions)"""
    tri = load(path)
    lo = tri.reshape(-1, 3).min(0)
    nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    area = np.linalg.norm(nrm, axis=1) / 2
    nz = nrm[:, 2] / np.maximum(2 * area, 1e-12)
    over = (nz < -np.cos(np.radians(45)) - 1e-6) & (tri[:, :, 2].min(1) > lo[2] + 0.3)
    return overhang_regions(tri, over, area, lo[2])


def thin_skins(tri, thin=0.6, step=0.4, min_area=4):
    """Rays on a step grid along X, Y and Z; solid spans thinner than `thin`.
    Flagged rays are eroded by two grid cells each way (>= 5 x 5 cells, i.e. a
    2 mm patch at the default grid) so sharp edges, down to ~30 deg wedges,
    don't count.
    Returns [(axis, mm2, thinnest mm, (lo xyz, hi xyz))], largest first."""
    out = []
    for ax in range(3):
        u, v = [k for k in range(3) if k != ax]
        P = tri[:, :, [u, v]]
        W = tri[:, :, ax]
        d = (P[:, 1, 0] - P[:, 0, 0]) * (P[:, 2, 1] - P[:, 0, 1]) - (P[:, 2, 0] - P[:, 0, 0]) * (P[:, 1, 1] - P[:, 0, 1])
        keep = np.abs(d) > 1e-9
        P, W, d = P[keep], W[keep], d[keep]
        lo = tri.reshape(-1, 3)[:, [u, v]].min(0) - step
        g0 = lo + 0.0137                      # off-grid so rays don't hit edges exactly
        i0 = np.ceil((P[:, :, 0].min(1) - g0[0]) / step).astype(int)
        i1 = np.floor((P[:, :, 0].max(1) - g0[0]) / step).astype(int)
        j0 = np.ceil((P[:, :, 1].min(1) - g0[1]) / step).astype(int)
        j1 = np.floor((P[:, :, 1].max(1) - g0[1]) / step).astype(int)
        ni, nj = np.maximum(i1 - i0 + 1, 0), np.maximum(j1 - j0 + 1, 0)
        n = ni * nj
        t = np.repeat(np.arange(len(P)), n)
        k = np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)
        gi = i0[t] + k // np.maximum(nj[t], 1)
        gj = j0[t] + k % np.maximum(nj[t], 1)
        x, y = g0[0] + gi * step, g0[1] + gj * step
        a, b, c = P[t, 0], P[t, 1], P[t, 2]
        l1 = ((b[:, 0] - x) * (c[:, 1] - y) - (c[:, 0] - x) * (b[:, 1] - y)) / d[t]
        l2 = ((c[:, 0] - x) * (a[:, 1] - y) - (a[:, 0] - x) * (c[:, 1] - y)) / d[t]
        l3 = 1 - l1 - l2
        ins = (l1 >= 0) & (l2 >= 0) & (l3 >= 0)
        gi, gj, t = gi[ins], gj[ins], t[ins]
        w = (l1[ins] * W[t, 0] + l2[ins] * W[t, 1] + l3[ins] * W[t, 2])
        if not len(w):
            continue
        H, Wd = gi.max() + 2, gj.max() + 2
        ray = gi * Wd + gj
        o = np.lexsort((w, ray))
        ray, w = ray[o], w[o]
        start = np.r_[0, np.where(np.diff(ray))[0] + 1]
        cnt = np.diff(np.r_[start, len(ray)])
        pos = np.arange(len(ray)) - np.repeat(start, cnt)
        even = np.repeat(cnt % 2 == 0, cnt)
        first = even & (pos % 2 == 0)
        fi = np.where(first)[0]
        span = w[fi + 1] - w[fi]
        bad = fi[span < thin]
        grid = np.zeros((H, Wd), bool)
        grid[ray[bad] // Wd, ray[bad] % Wd] = True
        er = grid.copy()
        for di in range(-2, 3):
            for dj in range(-2, 3):
                er &= np.roll(np.roll(grid, di, 0), dj, 1)
        if not er.any():
            continue
        # group by connected patch (4-neighbour flood fill on the eroded grid)
        seen = np.zeros_like(er)
        wmap = {}
        for r, ww, sp in zip(ray[bad], w[bad], span[span < thin]):
            wmap[r] = (ww, sp)
        for s0 in zip(*np.where(er)):
            if seen[s0]:
                continue
            stack, cells = [s0], []
            seen[s0] = True
            while stack:
                ci, cj = stack.pop()
                cells.append((ci, cj))
                for ni_, nj_ in ((ci + 1, cj), (ci - 1, cj), (ci, cj + 1), (ci, cj - 1)):
                    if 0 <= ni_ < H and 0 <= nj_ < Wd and er[ni_, nj_] and not seen[ni_, nj_]:
                        seen[ni_, nj_] = True
                        stack.append((ni_, nj_))
            cells = np.array(cells)
            ws = [wmap[ci * Wd + cj][0] for ci, cj in cells]
            sp = min(wmap[ci * Wd + cj][1] for ci, cj in cells)
            lo3, hi3 = np.zeros(3), np.zeros(3)
            lo3[u], hi3[u] = g0[0] + cells[:, 0].min() * step, g0[0] + cells[:, 0].max() * step
            lo3[v], hi3[v] = g0[1] + cells[:, 1].min() * step, g0[1] + cells[:, 1].max() * step
            lo3[ax], hi3[ax] = min(ws), max(ws)
            if len(cells) * step * step >= min_area:
                out.append(("XYZ"[ax], len(cells) * step * step, sp, (lo3, hi3)))
    return sorted(out, key=lambda r: -r[1])


def check(path, bed):
    tri = load(path)
    lo, hi = tri.reshape(-1, 3).min(0), tri.reshape(-1, 3).max(0)
    size = hi - lo
    fits = (size[0] <= bed[0] and size[1] <= bed[1]) or (size[1] <= bed[0] and size[0] <= bed[1])
    fits = fits and size[2] <= bed[2]
    nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    flat = (np.abs(tri[:, :, 2] - lo[2]).max(1) < 0.01) & (nrm[:, 2] < 0)
    base = np.linalg.norm(nrm[flat], axis=1).sum() / 2
    on_bed = base >= 20
    nz = nrm[:, 2] / np.maximum(np.linalg.norm(nrm, axis=1), 1e-12)
    above = tri[:, :, 2].min(1) > lo[2] + 0.3
    over = (nz < -np.cos(np.radians(45)) - 1e-6) & above
    overhang = np.linalg.norm(nrm[over], axis=1).sum() / 2
    regions = overhang_regions(tri, over, np.linalg.norm(nrm, axis=1) / 2, lo[2])
    skins = thin_skins(tri)
    known = next((why for pre, why in KNOWN_SKINS if os.path.basename(path).startswith(pre)), None)

    # weld vertices (OpenSCAD writes exact repeats), then count directed edges
    keys = np.round(tri.reshape(-1, 3), 4)
    _, idx = np.unique(keys, axis=0, return_inverse=True)
    f = idx.reshape(-1, 3)
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    directed = Counter()
    for a, b, c in f:
        directed[(a, b)] += 1
        directed[(b, c)] += 1
        directed[(c, a)] += 1
    bad = sum(1 for (a, b), n in directed.items() if n != 1 or directed.get((b, a), 0) != 1)
    watertight = bad == 0
    pieces = loose_bodies(tri, f)
    bodies = [b for b in pieces if not b[2]]
    voids = [b for b in pieces if b[2]]
    floating = [b for b in bodies if b[0][2] > lo[2] + 0.01]

    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    vol = np.einsum("ij,ij->i", a, np.cross(b, c)).sum() / 6.0
    copies = re.search(r"_x\d+\.stl$", path) is not None    # click_plunger_x4: separate on purpose
    # the brake plunger's B on its head breaks the mirror plane; it fits either side unmirrored
    marked = os.path.basename(path) in ("plunger_brake_x2.stl",)
    handed = copies and not marked and max(mirror_match(tri, ax) for ax in range(3)) < 0.85
    ok = fits and on_bed and watertight and vol > 0 and not floating and not handed
    flags = []
    if handed: flags.append("HANDED: no mirror plane, needs _right / _left files")
    if floating: flags.append(f"{len(floating)} FLOATING BODIES")
    elif len(bodies) > 1 and not copies: flags.append(f"{len(bodies)} SEPARATE BODIES")
    if voids: flags.append(f"{len(voids)} sealed voids")
    if not fits: flags.append("TOO BIG")
    if not on_bed: flags.append(f"no flat base ({base:.0f} mm2)")
    if not watertight: flags.append(f"{bad} open/non-manifold edges")
    if vol <= 0: flags.append("inverted")
    if regions: flags.append(f"HANGING EDGES {sum(r[1] for r in regions):.0f} mm (support?)")
    if skins and not known: flags.append(f"THIN SKIN {sum(r[1] for r in skins):.0f} mm2")
    print(f"{'OK  ' if ok else 'FAIL'} {os.path.basename(path):34s} {size[0]:6.1f} x {size[1]:6.1f} x {size[2]:6.1f}"
          f"  {vol / 1000:7.1f} cm3  base {base:6.0f} mm2  overhang {overhang:6.0f} mm2  {', '.join(flags)}")
    for a, hang, z0, z1, (x0, x1, y0, y1) in regions:
        print(f"       hanging edge {hang:5.0f} mm  (overhang {a:5.0f} mm2)  z {z0:5.1f}..{z1:5.1f}"
              f"  at x {x0:.0f}..{x1:.0f} y {y0:.0f}..{y1:.0f}")
    for ax, a, sp, (l3, h3) in skins:
        print(f"       {'known ' if known else ''}thin skin along {ax}  {a:5.1f} mm2  {sp:.2f} mm thick  x {l3[0]:.1f}..{h3[0]:.1f} y {l3[1]:.1f}..{h3[1]:.1f} z {l3[2]:.1f}..{h3[2]:.1f}")
    if skins and known:
        print(f"       (known: {known})")
    if len(bodies) > 1 and (floating or not copies):
        for l3, h3, _ in bodies[1:]:
            print(f"       {'floating' if l3[2] > lo[2] + 0.01 else 'loose'} body  x {l3[0]:.1f}..{h3[0]:.1f}"
                  f" y {l3[1]:.1f}..{h3[1]:.1f} z {l3[2]:.1f}..{h3[2]:.1f}")
    for l3, h3, _ in voids:
        print(f"       sealed void  x {l3[0]:.1f}..{h3[0]:.1f} y {l3[1]:.1f}..{h3[1]:.1f} z {l3[2]:.1f}..{h3[2]:.1f}")
    return ok


def mirror_match(tri, ax, grid=0.05):
    """Share of the vertices that land on a vertex again when the mesh is mirrored
    across its middle along axis ax (1.0 = a mirror plane there)."""
    v = np.unique(np.round(tri.reshape(-1, 3), 4), axis=0)
    c = (v.min(0) + v.max(0)) / 2
    w = v.copy()
    w[:, ax] = 2 * c[ax] - w[:, ax]
    have = {tuple(r) for r in np.round(v / grid).astype(int)}
    near = [np.array(d) for d in ((0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]
    q = np.round(w / grid).astype(int)
    return sum(any(tuple(r + d) in have for d in near) for r in q) / len(q)


def loose_bodies(tri, f):
    """Connected pieces of the mesh, biggest first: (min, max, is a sealed void).
    A void is a closed hollow inside the solid; its faces point inwards."""
    pts = tri.reshape(-1, 3)
    _, idx = np.unique(np.round(pts, 4), axis=0, return_inverse=True)
    idx = idx.ravel()
    par = list(range(idx.max() + 1))

    def root(i):
        while par[i] != i:
            par[i] = par[par[i]]
            i = par[i]
        return i
    for a, b, c in f:
        ra, rb, rc = root(a), root(b), root(c)
        par[rb] = ra
        par[rc] = ra
    lab = np.array([root(i) for i in idx])
    tlab = lab.reshape(-1, 3)[:, 0]
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    tvol = np.einsum("ij,ij->i", a, np.cross(b, c)) / 6.0
    out = []
    for r in np.unique(lab):
        p = pts[lab == r]
        out.append((len(p), p.min(0), p.max(0), tvol[tlab == r].sum() < 0))
    return [(l3, h3, void) for _, l3, h3, void in sorted(out, key=lambda b: -b[0])]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    bed = (220, 220, 250)
    for a in sys.argv[1:]:
        if a.startswith("--bed"):
            bed = tuple(float(x) for x in a.split("=", 1)[1].split(","))
    folder = args[0] if args else os.path.join(os.path.dirname(__file__), "..", "stl")
    files = sorted(glob.glob(os.path.join(folder, "*.stl")))
    results = [check(p, bed) for p in files]
    print(f"\n{sum(results)}/{len(results)} pass (bed {bed[0]:g} x {bed[1]:g} x {bed[2]:g})")
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
