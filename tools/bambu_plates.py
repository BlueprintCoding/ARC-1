#!/usr/bin/env python3
"""Build ready-to-print Bambu Studio projects (.3mf) for the prototype plates.

Each plate in build/plates/<n>_<name>/ gets <name>.3mf: the parts arranged on
the A1's textured PEI plate, the per-part walls / infill / support / brim
already set, and sliced. Open it in Bambu Studio, check, slice, print.

    python tools/bambu_plates.py            all plates
    python tools/bambu_plates.py 3 6        only plates 3 and 6

Needs Bambu Studio installed (its command line does the arranging and
slicing). The presets are read from Bambu Studio's own system profiles, with
their "inherits" / "include" chains resolved, because the command line does
not resolve them and would otherwise fall back to generic settings.
Run tools/export_stl.sh first.
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_stl import hanging      # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
STL = os.path.join(ROOT, "stl")
OUT = os.path.join(ROOT, "build", "plates")
EXE = r"C:\Program Files\Bambu Studio\bambu-studio.exe"
SYS = os.path.join(os.environ.get("APPDATA", ""), "BambuStudio", "system", "BBL")

PRINTER = "Bambu Lab A1 0.4 nozzle"
PROCESS = "0.20mm Standard @BBL A1"
PETG = "Bambu PETG HF @BBL A1"
TPU = "Generic TPU @BBL A1"      # eSUN TPU 95A, fed from the external spool, not the AMS lite


def s(walls, infill, **kw):
    """per-part settings"""
    d = {"wall_loops": str(walls), "sparse_infill_density": f"{infill}%"}
    d.update({k: str(v) for k, v in kw.items()})
    return d


SUPPORT = dict(enable_support=1, support_type="tree(auto)", support_on_build_plate_only=1)
BRIM = dict(brim_type="outer_only", brim_width=5)

# n, folder, filament, plate default, [(stl, copies, per-part settings or None)]
PLATES = [
    (1, "arm_right", PETG, s(5, 40), [
        ("arm_right", 1, None),
        ("coupler_right", 1, s(4, 40)),   # v0.7: disc flat on the bed, no support
        ("crank_right", 1, s(5, 100)),
        ("spacer_x2", 2, s(3, 40, **BRIM)),
        ("crank_ring_x2", 2, s(3, 40)),
        # the right brake plunger split at its peg hole (2026-10-22); through hole + T/B letter now
        ("plunger_brake_x2", 1, s(4, 40))]),
    # v0.7 (2026-10-22): the pod's walls split at z 50 (upper part in the lid), the gate is a
    # bolt-on insert printed standing on its outer end, the bulkhead is its own part (printed flat)
    (2, "pod_right", PETG, s(5, 30), [("pod_right", 1, None), ("gate_insert_right", 1, s(4, 40)),
                                       ("bulkhead_x2", 1, s(4, 40))]),
    # 2026-10-19: plate 3 split so the small spring parts fit in a short session
    # 2026-10-21: lids print top down and the sides flare out 21 mm over 12 mm (60 deg): tree
    # support, so one lid per plate (two supported parts fail the G-code conflict check)
    (3, "pod_lid_right", PETG, s(3, 20, **SUPPORT), [("pod_lid_right", 1, None)]),
    (15, "pod_lid_left", PETG, s(3, 20, **SUPPORT), [("pod_lid_left", 1, None)]),
    # 2026-10-21: validation plate for the 10-19..21 fixes (cad/test_v07.scad); only the neck
    # needs support (its socket roof, like the real head), so the plate has one supported part
    (16, "validation_v07", PETG, s(3, 15), [
        ("test_v07_gate", 1, s(3, 15, **BRIM)),
        ("test_v07_neck", 1, s(3, 15, **SUPPORT)),
        ("test_v07_axle", 1, None),
        ("test_v07_trigger", 1, s(4, 30, **BRIM)),
        ("test_v07_crank", 1, s(5, 100)),
        ("grip_retainer_x2", 1, None)]),
    (12, "spring_parts", PETG, s(4, 40), [
        ("plunger_thrust_x2", 2, s(6, 100)),
        ("plunger_brake_x2", 2, None),
        ("spring_seat_x8", 8, s(3, 40)),
        ("click_legs_x4", 4, s(4, 40, **BRIM))]),   # 2026-10-23: legged plungers
    # reprint: the click plungers from plate 12 had the roller gap floor 1 mm too high (2026-10-20)
    (13, "click_plungers_reprint", PETG, s(4, 40), [("click_plunger_x4", 4, None)]),
    # one head per plate: two heads with tree supports fail Bambu's G-code conflict check
    (4, "grip_head_right", PETG, s(4, 30, **SUPPORT), [("grip_head_right", 1, None)]),
    (10, "grip_head_left", PETG, s(4, 30, **SUPPORT), [("grip_head_left", 1, None)]),
    # 2026-10-26: + the left brake and thrust plungers: plate 12's (2026-10-19) have the blind peg pilot that split
    # the right one (LESSONS 5q)
    (5, "pod_left", PETG, s(5, 30), [("pod_left", 1, None), ("gate_insert_left", 1, s(4, 40)),
                                      ("bulkhead_x2", 1, s(4, 40)), ("plunger_brake_x2", 1, s(4, 40)),
                                      ("plunger_thrust_x2", 1, s(6, 100))]),
    # the left coupler is on plate 23 (nyloc cap, 2026-10-24); plate 11 printed the 21.5 mm spacer
    # for the right only (plate 1's two are the old 31 mm): the left one + its ring (2026-10-25)
    (6, "arm_left", PETG, s(5, 40), [
        ("arm_left", 1, None),
        ("crank_left", 1, s(5, 100)),
        ("spacer_x2", 1, s(3, 40, **BRIM)),
        ("crank_ring_x2", 1, s(3, 40, **BRIM))]),
    (7, "console_and_grip_parts", PETG, s(3, 20), [
        ("console", 1, None),
        ("grip_retainer_x2", 2, s(3, 40)),
        ("motor_sleeve_x2", 2, None),
        ("grip_head_cover_right", 1, None), ("grip_head_cover_left", 1, None)]),
    (8, "panel", PETG, s(3, 20), [
        ("console_panel", 1, None),
        ("shell_arm_guard", 1, s(3, 30))]),
    # v0.8 grips (2026-10-24): thin ridged tube; 2 walls, 15 % so it stays light and gives under the fingers
    (9, "TPU_grips", TPU, s(2, 15), [("grip_right", 1, None), ("grip_left", 1, None)]),
    # v0.7 grip (2026-10-21): plates 4 and 10 are the new heads; the caps (thumb button) and the
    # retainers (screw holes moved out with the thicker axle) replace plate 7's covers and retainers
    (14, "grip_caps_retainers_v07", PETG, s(3, 40), [("grip_head_cover_right", 1, None), ("grip_head_cover_left", 1, None),
                                                      ("grip_retainer_x2", 2, None)]),
    # 2026-10-21: plate 14 first went out with two right caps (the old _x2 export); the v0.7 cap is handed
    (18, "grip_cap_left", PETG, s(3, 40), [("grip_head_cover_left", 1, None)]),
    # 2026-10-23: the crank clamped in the bolt stack between a flanged spacer and a ring, the drive
    # pins only slide through it; plate 1 printed the old crank and the 31 mm spacer: the new crank,
    # its 21.5 mm spacer and the ring (+1 spare ring, it is small and greased in by hand)
    (11, "crank_right_reprint", PETG, s(5, 40), [("crank_right", 1, s(5, 100)),
                                                 ("spacer_x2", 1, s(3, 40, **BRIM)),
                                                 ("crank_ring_x2", 2, s(3, 40, **BRIM))]),
    # 2026-10-21: USB strain relief inside the console's rear wall (no drilling)
    (17, "usb_clamp", PETG, s(3, 40), [("usb_base", 1, None), ("usb_cap", 1, None)]),
    # 2026-10-23: the idle click and gate plungers tipped in their bores (stuck, then snapped) and the
    # V-notch let the roller drop 0.35 mm only: legged plungers for both + the coupler with a 1.6 mm notch
    (19, "click_gate_fix", PETG, s(4, 40), [("click_legs_x4", 4, s(4, 40, **BRIM)), ("coupler_right", 1, s(4, 40))]),
    # the right grip alone (plate 9 has both, 7.6 h): to test the whole right side first
    (20, "TPU_grip_right", TPU, s(2, 15), [("grip_right", 1, None)]),
    # 2026-10-25: the right one fits and works (twist springs a bit weak): its left twin
    (25, "TPU_grip_left", TPU, s(2, 15), [("grip_left", 1, None)]),
    # 2026-10-24: the 31 mm retainers could not pass the grip's 27.1 bore: axle-sized ones (26.5)
    (21, "grip_retainers_v07b", PETG, s(3, 40), [("grip_retainer_x2", 2, None)]),
    # 2026-10-24: the grub in the TPU grip stripped and the grip pulled off the pot shaft: PETG pot hubs
    # in a hex pocket of the grip (plates 9 and 20 re-sliced with the pocket); shims preload the twist springs
    # 2026-10-24: the coupler's grubs threaded into PETG and stripped, the coupler slipped on the bolt:
    # it now rides on the nyloc (12-point pocket, prints cap down). Both sides
    (23, "couplers_nyloc_cap", PETG, s(4, 40, **BRIM), [("coupler_right", 1, None), ("coupler_left", 1, None)]),
    # 2026-10-24: panel screws into captive nuts in wall blocks (a tall threaded column snapped)
    (24, "console_v08", PETG, s(3, 20), [("console", 1, None)]),
    (22, "pot_hubs_shims", PETG, s(4, 60), [("pot_hub_x2", 2, None), ("twist_shims", 2, s(3, 100, **BRIM))]),
    # 2026-10-27: a crank ring (outer wall's 608 <-> crank) got lost: one + a spare
    (26, "crank_ring", PETG, s(3, 40, **BRIM), [("crank_ring_x2", 2, None)]),
    # 2026-10-27: two spring seats (the M5 preload screw's tip <-> spring)
    (27, "spring_seats", PETG, s(3, 40, **BRIM), [("spring_seat_x8", 2, None)]),
    # 2026-10-29: the left crank's roller collar snapped at the plate (thrust preload tightened):
    # 9.2 mm collar + a cone into the plate
    (28, "crank_left_reprint", PETG, s(5, 40), [("crank_left", 1, s(5, 100))]),
    # 2026-10-29: sleeves under the thrust preload screws: at most 1.5 mm past the design preload
    (29, "preload_stops", PETG, s(3, 40, **BRIM), [("preload_stop_x2", 2, s(3, 100, **BRIM))]),
    # 2026-10-31: the left thrust plunger snapped at the root of its d 6 neck (the roller pushes 6-7 mm
    # above the axis at the stop): one d 10.4 cylinder (no neck) + r 0.7 fillet, solid. One per side (the right is v0.6 too)
    (30, "thrust_plungers_v07", PETG, s(6, 40), [("plunger_thrust_x2", 2, s(6, 100))]),
]

# ---------------------------------------------------------------- presets --
_index = {}


def _load_index():
    for kind in ("machine", "process", "filament"):
        for f in glob.glob(os.path.join(SYS, kind, "**", "*.json"), recursive=True):
            try:
                d = json.load(open(f, encoding="utf-8"))
            except (ValueError, OSError):
                continue
            if "name" in d:
                _index[(kind, d["name"])] = d


def flat(kind, d):
    """resolve "inherits" (parent first) and "include" (templates) like the GUI does"""
    out = flat(kind, _index[(kind, d["inherits"])]) if d.get("inherits") else {}
    for inc in d.get("include", []):
        t = _index[(kind, inc)]
        out.update({k: v for k, v in t.items() if k not in ("name", "instantiation", "type", "from", "setting_id")})
    out.update({k: v for k, v in d.items() if k != "include"})
    out.pop("inherits", None)
    return out


def write_presets(tmp, filament, default):
    m = flat("machine", _index[("machine", PRINTER)])
    f = flat("filament", _index[("filament", filament)])
    p = flat("process", _index[("process", PROCESS)])
    p.update(default)
    p.update({"name": "PodWheel", "print_settings_id": "PodWheel", "from": "User",
              "timelapse_type": "0", "curr_bed_type": "Textured PEI Plate",
              "enable_prime_tower": "0"})      # one filament: the tower only gets in the way
    paths = []
    for name, d in (("machine", m), ("process", p), ("filament", f)):
        path = os.path.join(tmp, name + ".json")
        json.dump(d, open(path, "w", encoding="utf-8"), indent=1)
        paths.append(path)
    return paths


# ---------------------------------------------------------- bambu studio --
def run(args, outdir):
    res = os.path.join(outdir, "result.json")
    if os.path.exists(res):
        os.remove(res)
    subprocess.run([EXE] + args, timeout=400, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r = json.load(open(res, encoding="utf-8"))
    os.remove(res)
    if r.get("return_code") != 0:
        raise RuntimeError(r.get("error_string"))
    return r


def set_part_settings(path3mf, per_name):
    """write per-object settings into Metadata/model_settings.config"""
    tmp = path3mf + ".tmp"
    with zipfile.ZipFile(path3mf) as zin, zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename == "Metadata/model_settings.config":
                text = data.decode("utf-8")

                def add(mo):
                    block = mo.group(0)
                    name = re.search(r'<metadata key="name" value="([^"]+)\.stl"/>', block).group(1)
                    extra = "".join(f'\n    <metadata key="{k}" value="{v}"/>' for k, v in per_name.get(name, {}).items())
                    return block.replace('<metadata key="extruder" value="1"/>',
                                         '<metadata key="extruder" value="1"/>' + extra, 1)
                text = re.sub(r"<object id=.*?</object>", add, text, flags=re.S)
                data = text.encode("utf-8")
            zout.writestr(item, data)
    os.replace(tmp, path3mf)


BED, EDGE, GAP = 256, 15, 12     # mm; GAP leaves room for brims and tree supports
HANG_WARN = 50                   # mm of hanging edge per region worth a look (check_stl.py lists them all)
PLATE_GAP = {1: 16}              # plate 1: the coupler's supports met the spacers' brims at 12


def _xyz(text):
    v = re.findall(r'<vertex x="([^"]+)" y="([^"]+)" z="([^"]+)"', text)
    return [tuple(map(float, t)) for t in v]


def layout(path3mf, gap=GAP):
    """Replace the auto-arrange (it packs parts so tightly that brims and
    supports collide) with rows of parts gap apart, largest first, centred."""
    with zipfile.ZipFile(path3mf) as z:
        names = z.namelist()
        model = z.read("3D/3dmodel.model").decode("utf-8")
        meshes = {n: z.read(n).decode("utf-8") for n in names if n.startswith("3D/Objects/")}
    boxes = {}
    for oid, body in re.findall(r'<object id="(\d+)"[^>]*>(.*?)</object>', model, re.S):
        xs, ys = [], []
        for path, tf in re.findall(r'<component p:path="([^"]+)"[^>]*transform="([^"]+)"', body):
            t = list(map(float, tf.split()))
            for x, y, _ in _xyz(meshes[path.lstrip("/")]):
                xs.append(x + t[9]); ys.append(y + t[10])
        boxes[oid] = (min(xs), max(xs), min(ys), max(ys))
    items = re.findall(r'<item objectid="(\d+)"', model)
    order = sorted(items, key=lambda o: -(boxes[o][3] - boxes[o][2]))
    rows, row, w = [], [], 0
    for o in order:
        bw = boxes[o][1] - boxes[o][0]
        if row and w + gap + bw > BED - 2 * EDGE:
            rows.append(row); row, w = [], 0
        w += (gap if row else 0) + bw; row.append(o)
    rows.append(row)
    depth = sum(max(boxes[o][3] - boxes[o][2] for o in r) for r in rows) + gap * (len(rows) - 1)
    if depth > BED - 2 * EDGE:
        raise RuntimeError(f"parts don't fit on one plate ({depth:.0f} mm deep)")
    pos, y = {}, (BED - depth) / 2
    for r in rows:
        rw = sum(boxes[o][1] - boxes[o][0] for o in r) + gap * (len(r) - 1)
        rd = max(boxes[o][3] - boxes[o][2] for o in r)
        x = (BED - rw) / 2
        for o in r:
            x0, x1, y0, y1 = boxes[o]
            pos[o] = (x - x0, y + (rd - (y1 - y0)) / 2 - y0)
            x += x1 - x0 + gap
        y += rd + gap

    def move(mo):
        o = mo.group(1)
        t = mo.group(2).split()
        t[:9] = "1 0 0 0 1 0 0 0 1".split()       # undo the arrange's rotations: parts lie as exported
        t[9], t[10] = f"{pos[o][0]:.4f}", f"{pos[o][1]:.4f}"
        return mo.group(0).replace(mo.group(2), " ".join(t))
    model = re.sub(r'<item objectid="(\d+)"[^>]*transform="([^"]+)"', move, model)
    _rewrite(path3mf, {"3D/3dmodel.model": model.encode("utf-8")})


def _rewrite(path3mf, replace):
    tmp = path3mf + ".tmp"
    with zipfile.ZipFile(path3mf) as zin, zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            zout.writestr(item, replace.get(item.filename, zin.read(item.filename)))
    os.replace(tmp, path3mf)


def build(plate):
    n, name, filament, default, parts = plate
    outdir = os.path.join(OUT, f"{n}_{name}")
    os.makedirs(outdir, exist_ok=True)
    final = os.path.join(outdir, f"plate{n}_{name}.3mf")
    with tempfile.TemporaryDirectory() as tmp:
        machine, process, fil = write_presets(tmp, filament, default)
        stls = []
        for stl, copies, _ in parts:
            src = os.path.join(STL, stl + ".stl")
            shutil.copy(src, outdir)
            stls += [src] * copies
        stage = os.path.join(tmp, "stage.3mf")
        common = ["--load-settings", f"{machine};{process}", "--load-filaments", fil, "--outputdir", tmp]
        run(["--arrange", "1", "--orient", "0"] + common + ["--export-3mf", "stage.3mf"] + stls, tmp)
        layout(stage, PLATE_GAP.get(n, GAP))
        set_part_settings(stage, {stl: d for stl, _, d in parts if d})
        r = run(["--slice", "1"] + common + ["--export-3mf", os.path.basename(final), stage], tmp)
        shutil.copy(os.path.join(tmp, os.path.basename(final)), final)
    for stl, _, d in parts:     # edges over the void on parts printed without support
        if (d or default).get("enable_support") != "1":
            for a, hang, z0, z1, _ in hanging(os.path.join(STL, stl + ".stl")):
                if hang >= HANG_WARN and a / hang >= 1.0:   # reaching out 1 mm+ (shallow grooves print fine)
                    print(f"   ! {stl}: {hang:.0f} mm of edge over nothing at z {z0:.1f}..{z1:.1f} (support or reshape?)")
    p = r["sliced_plates"][0]
    grams = sum(f["total_used_g"] for f in p["filaments"])
    print(f"plate {n} {name:24s} {p['total_predication'] / 3600:5.1f} h  {grams:6.0f} g  "
          f"{len(p['objects'])} parts  {p.get('warning_message') or ''}")


PLA = "Bambu PLA Basic @BBL A1"

# One complete mechanism build (no v0.6 shell), from the print list in BUILD_GUIDE C2,
# with the per-part settings the prototype plates above settled on.
# python tools/bambu_plates.py --release  ->  build/release_plates/
RELEASE = [
    (1, "arm_right", PETG, s(5, 40), [
        ("arm_right", 1, None), ("crank_right", 1, s(5, 100)), ("coupler_right", 1, s(4, 40, **BRIM)),
        ("spacer_x2", 1, s(3, 40, **BRIM)), ("crank_ring_x2", 1, s(3, 40, **BRIM)),
        ("plunger_brake_x2", 1, s(4, 40)), ("plunger_thrust_x2", 1, s(6, 100))]),
    (2, "arm_left", PETG, s(5, 40), [
        ("arm_left", 1, None), ("crank_left", 1, s(5, 100)), ("coupler_left", 1, s(4, 40, **BRIM)),
        ("spacer_x2", 1, s(3, 40, **BRIM)), ("crank_ring_x2", 1, s(3, 40, **BRIM)),
        ("plunger_brake_x2", 1, s(4, 40)), ("plunger_thrust_x2", 1, s(6, 100))]),
    (3, "pod_right", PETG, s(5, 30), [("pod_right", 1, None), ("gate_insert_right", 1, s(4, 40)),
                                       ("bulkhead_x2", 1, s(4, 40))]),
    (4, "pod_left", PETG, s(5, 30), [("pod_left", 1, None), ("gate_insert_left", 1, s(4, 40)),
                                      ("bulkhead_x2", 1, s(4, 40))]),
    (5, "pod_lid_right", PETG, s(3, 20, **SUPPORT), [("pod_lid_right", 1, None)]),
    (6, "pod_lid_left", PETG, s(3, 20, **SUPPORT), [("pod_lid_left", 1, None)]),
    (7, "grip_head_right", PETG, s(4, 30, **SUPPORT), [("grip_head_right", 1, None)]),
    (8, "grip_head_left", PETG, s(4, 30, **SUPPORT), [("grip_head_left", 1, None)]),
    (9, "small_parts", PETG, s(4, 40), [
        ("spring_seat_x8", 8, s(3, 40, **BRIM)), ("click_legs_x4", 4, s(4, 40, **BRIM)),
        ("grip_retainer_x2", 2, s(3, 40)), ("motor_sleeve_x2", 2, None),
        ("pot_hub_x2", 2, s(4, 60)), ("twist_shims", 2, s(3, 100, **BRIM)),
        ("preload_stop_x2", 2, s(3, 100, **BRIM)), ("usb_base", 1, s(3, 40)), ("usb_cap", 1, s(3, 40))]),
    (10, "console", PETG, s(3, 20), [("console", 1, None)]),
    (11, "covers_PLA", PLA, s(3, 20), [("arm_cap_x2", 2, None), ("grip_head_cover_right", 1, None),
                                        ("grip_head_cover_left", 1, None)]),
    (12, "grips_TPU", TPU, s(2, 15), [("grip_right", 1, None), ("grip_left", 1, None)]),
    (13, "console_lid_PLA", PLA, s(3, 20), [("console_lid", 1, None)]),
    # light build (no shell): the button panel replaces the lid; same settings as prototype plate 8
    (14, "console_panel", PETG, s(3, 20), [("console_panel", 1, None), ("shell_arm_guard", 1, s(3, 30))]),
]


if __name__ == "__main__":
    _load_index()
    args = sys.argv[1:]
    plates = PLATES
    if "--release" in args:
        args.remove("--release")
        plates, OUT = RELEASE, os.path.join(ROOT, "build", "release_plates")
    only = [int(a) for a in args]
    for plate in plates:
        if not only or plate[0] in only:
            build(plate)
