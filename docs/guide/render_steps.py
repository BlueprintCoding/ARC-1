"""PodWheel build guide: one line drawing per assembly step (Blender 4.1+, EEVEE + Freestyle).

    blender -b -P docs/guide/render_steps.py -- [step ...] [--preview]

Each step shows what is already built in light grey and the parts it adds in
the accent tint, pulled out along the way they go in, with an arrow. Writes
docs/guide/build/raw/<step>.png (transparent); docs/guide/finish_images.py
flattens and crops them into docs/guide/img/.

Parts come from the files the rest of the project already exports, all in the
same assembly frame (right pod = pod frame, lever at idle):
  sim:<name>  sim/PodWheelSim/Meshes        (tools/export_sim.sh)
  mod:<name>  marketing/models              (marketing/build_models.sh)
  x:<name>    marketing/models/x            (marketing/exploded.scad)
  hw:<name>   docs/guide/build/hw           (docs/guide/hw.scad)
  anim:<name> docs/guide/build/anim         (docs/guide/anim.scad via build_anim.py)
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
SRC = {
    "sim": os.path.join(ROOT, "sim", "PodWheelSim", "Meshes"),
    "mod": os.path.join(ROOT, "marketing", "models"),
    "x": os.path.join(ROOT, "marketing", "models", "x"),
    "hw": os.path.join(HERE, "build", "hw"),
    "anim": os.path.join(HERE, "build", "anim"),   # docs/guide/build_anim.py, the same pieces as the 3D view
}
OUT = os.path.join(HERE, "build", "raw")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = "--preview" in argv
ONLY = [a for a in argv if not a.startswith("--")]

# ------------------------------------------------------------------ helpers --
TH = math.atan(44 / 140)                         # console panel slope (body.scad theta)
def N(d):                                        # d mm along the panel normal
    return (0, -d * math.sin(TH), d * math.cos(TH))
G = (0, math.cos(math.radians(-30)), math.sin(math.radians(-30)))   # gate housing axis (gate_phi)
def GATE(d):
    return tuple(c * d for c in G)

# camera directions (from the target towards the camera)
OUTSIDE = (0.62, -0.62, 0.48)                    # right pod from outside, front, above
INTO = (0.42, -0.5, 0.76)                        # down into the open pod
UNDER = (0.55, -0.6, -0.45)                      # from below (idle click)
GATEV = (0.7, 0.55, -0.2)                        # the gate housing, from the front, low
GRIPV = (0.45, -0.75, 0.48)
CONSOLE = (0.55, -0.7, 0.55)
WHOLE = (0.55, -0.8, 0.5)
EDGE = tuple(a + 0.3 * b for a, b in zip((0.5, -0.8 * math.cos(TH), -0.8 * math.sin(TH)), N(1)))   # along the panel, a little above

POD = ["sim:pod_r"]
PIVOT = ["x:bearing1", "x:bearing2"]
TUBES = ["mod:plungers_right", "mod:springs_right", "x:seats", "x:pegs", "x:preload_thrust", "x:preload_brake"]
CRANK = ["sim:crank_r", "sim:crank_roller_r", "x:rolleraxle", "x:spacer"]
LEVER = ["x:washer", "sim:arm_r", "x:bolt", "x:drivepins"]
COUPLER = ["sim:coupler_r", "x:nut", "x:pot"]
CLICK = ["sim:click_r", "sim:click_roller_r", "x:click_spring", "x:click_screw"]
GATE_P = ["sim:gate_r", "sim:gate_roller_r", "hw:gate_spring", "hw:gate_seat", "hw:gate_nut", "hw:gate_screw"]
HEAD = ["anim:head", "anim:btn_trigger", "anim:btn_thumb", "anim:sleeve", "anim:twist_pot", "anim:retainer", "anim:twist_springs", "anim:grip"]
HEAD_DONE = HEAD + ["anim:neckscrews", "anim:head_cover"]
POD_DONE = POD + PIVOT + TUBES + CRANK + LEVER + COUPLER + CLICK + GATE_P + ["sim:cap_r"]
SIDE_R = ["sim:pod_r", "sim:arm_r", "sim:cap_r", "sim:head_r", "sim:head_cover_r", "sim:grip_r", "sim:coupler_r", "sim:crank_r"]   # sim meshes: v0.7 since 2026-10-21
SIDE_L = [p[:-1] + "l" for p in SIDE_R]
CON = ["anim:console", "anim:breadboard", "anim:arduino", "anim:pcf", "anim:usb_clamp", "anim:usb_cable"]
PANEL = ["sim:panel_v05", "mod:con_bezels", "mod:con_red", "mod:con_dark", "mod:con_led", "sim:panel_guard", "hw:toggle"]
SHELL = ["sim:shell_bridge", "sim:shell_cheek_r", "sim:shell_cheek_l", "sim:shell_roof", "sim:shell_bezel", "sim:shell_screen",
         "sim:shell_red", "sim:shell_orange", "sim:shell_blue", "sim:shell_knobs", "sim:shell_toggle"]


def new(parts, off, arrow=True):
    return dict(parts=parts, off=off, arrow=arrow)


# step id: base parts (grey), new groups (tinted, pulled out by off mm), camera dir, ortho zoom
STEPS = {
    "e1_bearings": dict(base=POD, new=[new(["x:bearing1"], (60, 0, 0)), new(["x:bearing2"], (0, 0, 70))], view=OUTSIDE),
    "e2_springs": dict(base=POD + PIVOT, new=[new(["mod:plungers_right"], (0, 0, 55)), new(["mod:springs_right"], (0, 0, 85), False),
                                             new(["x:seats"], (0, 0, 110), False)], view=INTO),
    "e3_preload": dict(base=POD + PIVOT + TUBES[:3], new=[new(["x:pegs"], (0, 0, 45)), new(["x:preload_thrust"], (0, -55, 0)),
                                                          new(["x:preload_brake"], (0, 60, 0))], view=INTO),
    "e4_crank": dict(base=POD + PIVOT + TUBES, new=[new(["sim:crank_r", "sim:crank_roller_r", "x:rolleraxle"], (0, 0, 80)),
                                                    new(["x:spacer"], (0, 0, 120))], view=INTO),
    "e5_pivot": dict(base=POD + PIVOT + TUBES + CRANK, new=[new(["x:washer"], (40, 0, 0), False), new(["sim:arm_r"], (85, 0, 0)),
                                                            new(["x:bolt"], (150, 0, 0), False)], view=OUTSIDE),
    "e6_pins": dict(base=POD + PIVOT + TUBES + CRANK + LEVER[:3], new=[new(["x:drivepins"], (60, 0, 0))], view=OUTSIDE),
    "e7_coupler": dict(base=POD + PIVOT + TUBES + CRANK + LEVER, new=[new(["x:nut"], (0, 0, 100), False), new(["sim:coupler_r"], (0, 0, 70))], view=INTO),
    "e8_pot": dict(base=POD + PIVOT + TUBES + CRANK + LEVER + COUPLER[:2], new=[new(["x:pot"], (0, 0, 70))], view=INTO),
    "e9_click": dict(base=POD + PIVOT + TUBES + CRANK + LEVER + COUPLER, new=[new(["sim:click_r", "sim:click_roller_r"], (0, 0, -40)),
                                                                              new(["x:click_spring"], (0, 0, -65), False),
                                                                              new(["x:click_screw"], (0, 0, -100))], view=UNDER, focus=True),
    "e10_gate": dict(base=POD + PIVOT + TUBES + CRANK + LEVER + COUPLER + CLICK,
                     new=[new(["sim:gate_r", "sim:gate_roller_r"], GATE(40)), new(["hw:gate_spring", "hw:gate_seat"], GATE(62), False),
                          new(["hw:gate_nut"], (0, 0, -40)), new(["hw:gate_screw"], GATE(95))], view=GATEV, focus=True),
    "e11_cap": dict(base=POD_DONE[:-1], new=[new(["sim:cap_r"], (45, 0, 0))], view=OUTSIDE),
    "f1_buttons": dict(base=["anim:head"], new=[new(["anim:btn_trigger"], (0, 45, 0)), new(["anim:btn_thumb"], (-45, 0, 0))], view=GRIPV),
    "f2_haptics": dict(base=HEAD[:3], new=[new(["anim:sleeve", "anim:motor"], (110, 0, 0))], view=GRIPV),
    "f3_pot": dict(base=HEAD[:4], new=[new(["anim:twist_pot"], (60, 0, 0)), new(["anim:retainer"], (95, 0, 0), False)],
                   view=GRIPV),
    "f4_grip": dict(base=HEAD[:6], new=[new(["anim:twist_springs"], (0, 0, 35), False), new(["anim:grip"], (120, 0, 0))], view=GRIPV),
    "f5_dress": dict(base=["anim:grip"], new=[new(["anim:grip_ring"], (-40, 0, 0), False), new(["anim:grip_collar"], (60, 0, 0)),
                                             new(["anim:grip_nozzle"], (100, 0, 0), False)], view=GRIPV),
    "f6_head": dict(base=POD_DONE, new=[new(HEAD, (0, 0, 70)), new(["anim:neckscrews"], (0, -55, 70)), new(["anim:head_cover"], (-45, 0, 70), False)],
                    view=OUTSIDE),
    "g1_board": dict(base=["anim:console"], new=[new(["anim:breadboard", "anim:arduino", "anim:pcf"], (0, 0, 70)),
                                                 new(["anim:usb_clamp"], (0, 0, 45), False), new(["anim:usb_cable"], (0, 60, 0), False)], view=CONSOLE),
    "g2_panel": dict(base=CON, new=[new(["sim:panel_v05"], N(70)), new(["mod:con_bezels", "mod:con_red", "mod:con_dark"], N(120)),
                                    new(["mod:con_led"], N(-25), False)], view=CONSOLE),
    "g3_toggle": dict(base=["sim:panel_v05", "mod:con_bezels", "mod:con_red", "mod:con_dark", "mod:con_led"],
                      new=[new(["hw:toggle"], N(-40)), new(["sim:panel_guard"], N(40))], view=EDGE, focus=True),
    "h1_join": dict(base=CON + PANEL, new=[new(SIDE_R, (90, 0, 0)), new(SIDE_L, (-90, 0, 0))], view=WHOLE),
    "h3_lids": dict(base=CON + PANEL + SIDE_R + SIDE_L, new=[new(["sim:pod_lid_r"], (0, 0, 60)), new(["sim:pod_lid_l"], (0, 0, 60))], view=WHOLE),
    "i4_shell": dict(base=["sim:shell_bridge"], new=[new(["sim:shell_cheek_r"], (0, 90, 30)), new(["sim:shell_cheek_l"], (0, -90, 30))],
                     view=(0.3, -0.75, 0.6)),
    "i8_fit": dict(base=["sim:console", "sim:panel"] + SIDE_R + SIDE_L + ["sim:pod_lid_r", "sim:pod_lid_l"], new=[new(SHELL, (0, 0, 150))], view=WHOLE),
    "i9_nacelles": dict(base=["sim:console", "sim:panel"] + SIDE_R + SIDE_L + ["sim:pod_lid_r", "sim:pod_lid_l"] + SHELL,
                        new=[new(["sim:shell_nacelle_r"], (110, 0, 0)), new(["sim:shell_nacelle_l"], (-110, 0, 0))], view=WHOLE),
    "j_proto": dict(base=CON + PANEL + SIDE_R + SIDE_L + ["sim:pod_lid_r", "sim:pod_lid_l"], new=[], view=WHOLE),
    "j_full": dict(base=["sim:console", "sim:panel"] + SIDE_R + SIDE_L + ["sim:pod_lid_r", "sim:pod_lid_l"] + SHELL +
                   ["sim:shell_nacelle_r", "sim:shell_nacelle_l", "sim:grip_ring_r", "sim:grip_collar_r", "sim:grip_nozzle_r",
                    "sim:grip_ring_l", "sim:grip_collar_l", "sim:grip_nozzle_l"], new=[], view=WHOLE),
}

INK = (0.07, 0.075, 0.09)
GREY = (0.80, 0.81, 0.83)
TINT = (1.0, 0.80, 0.55)
ACCENT = (0.93, 0.36, 0.08)


# ------------------------------------------------------------------- scene --
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 8 if PREVIEW else 32
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.resolution_x, sc.render.resolution_y = (1500, 1100)
    sc.render.resolution_percentage = 50 if PREVIEW else 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (1, 1, 1, 1)
    bg.inputs["Strength"].default_value = 0.75
    # Freestyle: outlines, borders and sharp creases in ink
    sc.render.use_freestyle = True
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 1.3 if PREVIEW else 2.0
    vl = sc.view_layers[0]
    fs = vl.freestyle_settings
    fs.crease_angle = math.radians(128)
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ink")
    ls.select_by_visibility = True
    ls.visibility = "VISIBLE"
    ls.select_by_edge_types = True
    ls.select_silhouette = ls.select_border = ls.select_crease = True
    ls.select_external_contour = True
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = INK
    ls.linestyle.thickness = 2.0 if not PREVIEW else 1.3
    return sc


def material(name, color, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = 0.9
    for k in ("Specular IOR Level", "Specular"):
        if k in b.inputs:
            b.inputs[k].default_value = 0.1
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def import_stl(ref):
    src, name = ref.split(":")
    path = os.path.join(SRC[src], name + ".stl")
    before = set(bpy.data.objects)
    bpy.ops.wm.stl_import(filepath=path)
    o = (set(bpy.data.objects) - before).pop()
    o.scale = (0.001,) * 3
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.shade_flat()
    o.select_set(False)
    return o


def _orient(o, q, mat):
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = q
    o.data.materials.append(mat)
    return o


def arrow(a, b, mat, r):
    """an arrow from a to b (metres): shaft + cone, the cone's tip at b"""
    d = b - a
    L, u = d.length, d.normalized()
    head = min(r * 6, L * 0.5)
    q = d.to_track_quat("Z", "Y")
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=L - head, location=a + u * (L - head) / 2, vertices=16)
    shaft = _orient(bpy.context.object, q, mat)
    bpy.ops.mesh.primitive_cone_add(radius1=r * 2.6, radius2=0, depth=head, location=b - u * head / 2, vertices=24)
    return [shaft, _orient(bpy.context.object, q, mat)]


def dashes(a, b, mat, r, dash, gap):
    d = b - a
    L, u = d.length, d.normalized()
    q = d.to_track_quat("Z", "Y")
    out, t = [], 0.0
    while t < L:
        seg = min(dash, L - t)
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=seg, location=a + u * (t + seg / 2), vertices=8)
        out.append(_orient(bpy.context.object, q, mat))
        t += dash + gap
    return out


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    return lo, hi, pts


def frame(sc, pts, view, zoom=1.0):
    """orthographic camera on these points; returns the picture's width in metres"""
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    centre = (lo + hi) / 2
    fwd = -Vector(view).normalized()
    right = fwd.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(fwd).normalized()
    xs = [(p - centre).dot(right) for p in pts]
    ys = [(p - centre).dot(up) for p in pts]
    cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    aspect = sc.render.resolution_x / sc.render.resolution_y
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    target = centre + right * cx + up * cy
    cam.location = target - fwd * 2.0
    cam.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(w, h * aspect) * 1.15 * zoom
    cam.data.clip_end = 10
    # key light from upper left of the view, so the faces read
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.data.energy = 2.2
    sun.data.use_shadow = False
    sun.rotation_euler = (-fwd + up * 0.9 - right * 0.6).normalized().to_track_quat("Z", "Y").to_euler()
    return cam.data.ortho_scale


def render_step(sid, spec):
    sc = reset()
    grey, tint, acc, ink = material("grey", GREY), material("tint", TINT), material("accent", ACCENT, 0.6), material("ink", INK)
    objs, focus, moves = [], [], []
    for ref in spec["base"]:
        o = import_stl(ref)
        o.data.materials.append(grey)
        objs.append(o)
    for g in spec["new"]:
        off = Vector(g["off"]) * 0.001
        group = [import_stl(ref) for ref in g["parts"]]
        for o in group:
            o.data.materials.append(tint)
        bpy.context.view_layer.update()
        lo, hi, pts = bbox(group)
        for o in group:
            o.location = off
        objs += group
        focus += pts + [p + off for p in pts]               # the seat and the pulled-out part
        moves.append((g, off, lo, hi))
    bpy.context.view_layer.update()
    pts = focus if spec.get("focus") else bbox(objs)[2] + focus
    S = frame(sc, pts, spec["view"], spec.get("zoom", 1.25 if spec.get("focus") else 1.0))
    # marks sized to the picture, not to the parts
    fwd = -Vector(spec["view"]).normalized()
    marks = []
    for g, off, lo, hi in moves:
        if off.length == 0:
            continue
        home, n, size = (lo + hi) / 2, off.normalized(), hi - lo
        marks += dashes(home, home + off, ink, S * 0.0016, S * 0.011, S * 0.007)
        if g["arrow"]:
            # beside the part, on the side facing up the picture
            perp = fwd.cross(n)
            perp = perp.normalized() if perp.length > 1e-3 else Vector((0, 0, 1))
            if perp.z < 0:
                perp = -perp
            side = abs(size.x * perp.x) / 2 + abs(size.y * perp.y) / 2 + abs(size.z * perp.z) / 2
            mid = home + off * 0.5 + perp * min(side + S * 0.035, S * 0.12)
            L = min(S * 0.11, max(off.length * 0.7, S * 0.06))
            marks += arrow(mid + n * L / 2, mid - n * L / 2, acc, S * 0.0055)
    # the drawing, then the marks alone on a second layer, so nothing hides them
    sc.render.filepath = os.path.join(OUT, sid + ".png")
    for o in marks:
        o.hide_render = True
    bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o not in marks
    sc.render.filepath = os.path.join(OUT, sid + "_arrows.png")
    bpy.ops.render.render(write_still=True)
    print("wrote", sid)


os.makedirs(OUT, exist_ok=True)
for sid, spec in STEPS.items():
    if ONLY and sid not in ONLY:
        continue
    render_step(sid, spec)
