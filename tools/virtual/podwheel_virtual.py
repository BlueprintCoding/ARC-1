"""PodWheel virtual controller.

Feels the PodWheel in a real game before you build one. It creates a virtual
Xbox 360 controller (ViGEmBus) and drives it with exactly the same podracer
mixing as the firmware: the gains, deadzones and curves are read from
firmware/PodWheel/config.h and the lever travel from cad/params.scad.

Input
  * A real gamepad (your PS5 controller) in twin-lever mode:
      left stick up/down ... left engine lever     right stick up/down ... right engine lever
      L2 / R2 .............. roll the grips (pitch up / down)
      buttons .............. passed through with the PodWheel layout
  * Keyboard / mouse in this window (handy for checking without a pad).

    python podwheel_virtual.py            run it
    python podwheel_virtual.py --selftest check the mixing and exit
"""
import argparse
import atexit
import json
import math
import os
import re
import subprocess
import sys
import threading
import time

os.environ.setdefault("SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", "1")   # keep reading the pad while the game has focus
os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import autocal  # noqa: E402
ACLI = os.environ.get("ARDUINO_CLI", "arduino-cli")   # arduino-cli on the PATH, or set ARDUINO_CLI
FQBN_DEBUG = "arduino:avr:micro"      # the debug build: serial + HID, what --serial reads


# ----------------------------------------------------------- firmware mix --
VIEW_BTN = 12   # index of BT_VIEW in the firmware's "btn" string (types.h)


def read_config():
    """Pull the tuning constants out of the firmware so both stay in sync."""
    cfg = {"YAW_GAIN": 1.6, "YAW_DEADZONE": 0.05, "YAW_EXPO": 0.35, "YAW_MIN_OUT": 0.0, "YAW_SMOOTH_MS": 0.0, "PITCH_DEADZONE": 0.06,
           "PITCH_EXPO": 0.25, "LEVER_IDLE_DEADZONE_DEG": 1.5, "INVERT_PITCH": False,
           "THRUST_MODE": "MAX", "lever_fwd": 50.0, "lever_gate": 40.0, "lever_back": 15.0,
           "AB_ON_DEG": 2.5, "AB_OFF_DEG": 1.0, "AB_CANCEL_DEG": 5.0, "AB_NEED_BOTH": False, "AB_MODE": "HOLD",
           "LEVER_BRAKE_ENABLED": True}
    try:
        src = open(os.path.join(ROOT, "firmware", "PodWheel", "config.h"), encoding="utf-8").read()
        for name, val in re.findall(r"const\s+float\s+(\w+)\s*=\s*([-\d.]+)f?\s*;", src):
            cfg[name] = float(val)
        m = re.search(r"const\s+bool\s+INVERT_PITCH\s*=\s*(true|false)", src)
        if m:
            cfg["INVERT_PITCH"] = m.group(1) == "true"
        m = re.search(r"THRUST_MODE\s*=\s*THRUST_MODE_(MAX|AVG)", src)
        if m:
            cfg["THRUST_MODE"] = m.group(1)
        m = re.search(r"const\s+bool\s+LEVER_BRAKE_ENABLED\s*=\s*(true|false)", src)
        if m:
            cfg["LEVER_BRAKE_ENABLED"] = m.group(1) == "true"
        m = re.search(r"AB_MODE\s*=\s*AB_MODE_(HOLD|TAP|TOGGLE|LATCH|ZONE)", src)
        if m:
            cfg["AB_MODE"] = m.group(1)
        m = re.search(r"const\s+bool\s+AB_NEED_BOTH\s*=\s*(true|false)", src)
        if m:
            cfg["AB_NEED_BOTH"] = m.group(1) == "true"
    except OSError:
        print("config.h not found, using built-in defaults")
    try:
        src = open(os.path.join(ROOT, "cad", "params.scad"), encoding="utf-8").read()
        for name in ("lever_fwd", "lever_gate", "lever_back"):
            m = re.search(rf"^{name}\s*=\s*([\d.]+)", src, re.M)
            if m:
                cfg[name] = float(m.group(1))
    except OSError:
        pass
    return cfg


def clamp(v, lo, hi):
    return lo if v < lo else hi if v > hi else v


def deadzone(v, dz):
    if abs(v) <= dz:
        return 0.0
    return math.copysign((abs(v) - dz) / (1 - dz), v)


def expo(v, e):
    return (1 - e) * v + e * v * v * v


class Mixer:
    """Python twin of mixPodracer() in PodWheel.ino."""

    def __init__(self, cfg):
        self.c = cfg
        self.through = [False, False]
        self.ab_was, self.ab_on, self.ab_latched, self.tap_until = False, False, False, 0.0

    def idle_deadzone(self, deg):
        m = abs(deg) - self.c["LEVER_IDLE_DEADZONE_DEG"]
        return 0.0 if m <= 0 else math.copysign(m, deg)

    def mix(self, lever_l, lever_r, twist_l, twist_r):
        c = self.c
        dz = c["LEVER_IDLE_DEADZONE_DEG"]
        raw = [clamp(x, -c["lever_back"], c["lever_fwd"]) for x in (lever_l, lever_r)]
        # afterburner: on AB_ON_DEG past the gate, off under AB_OFF_DEG
        for i in (0, 1):
            past = raw[i] - c["lever_gate"]
            if past > c["AB_ON_DEG"]:
                self.through[i] = True
            elif past < c["AB_OFF_DEG"]:
                self.through[i] = False
        ab_now = all(self.through) if c["AB_NEED_BOTH"] else any(self.through)
        if ab_now and not self.ab_was:                       # pushed through the gate
            self.ab_on = not self.ab_on
            self.ab_latched = True
            self.tap_until = time.monotonic() + 0.1
        self.ab_was = ab_now
        if raw[0] <= -c["AB_CANCEL_DEG"] and raw[1] <= -c["AB_CANCEL_DEG"]:   # both pulled back
            self.ab_latched = False
        if c["AB_MODE"] == "ZONE" and not any(self.through):    # both back under the gate
            self.ab_latched = False
        ab = {"HOLD": ab_now, "TOGGLE": self.ab_on, "LATCH": self.ab_latched, "ZONE": self.ab_latched}.get(c["AB_MODE"], time.monotonic() < self.tap_until)
        # past the gate: full thrust; yaw keeps the whole travel (steers in the afterburner zone)
        fwd, back = c["lever_gate"] - dz, c["lever_back"] - dz
        a = [self.idle_deadzone(x) for x in raw]
        t = [clamp(x / fwd, 0, 1) for x in a]
        n = [t[i] - clamp(-a[i] / back, 0, 1) for i in (0, 1)]   # -1 full brake .. +1 full thrust
        thrust = max(t) if c["THRUST_MODE"] == "MAX" else (t[0] + t[1]) / 2
        brake = clamp(-(n[0] + n[1]) / 2, 0, 1) + 0.0 if c["LEVER_BRAKE_ENABLED"] else 0.0   # + 0.0: no -0.0
        # yaw from the angle difference: same feel on both sides of idle
        yaw = expo(deadzone(clamp((a[0] - a[1]) / fwd * c["YAW_GAIN"], -1, 1), c["YAW_DEADZONE"]), c["YAW_EXPO"])
        if yaw:                                                 # jump the game's own stick deadzone
            yaw = math.copysign(c["YAW_MIN_OUT"] + (1 - c["YAW_MIN_OUT"]) * abs(yaw), yaw)
        tw = twist_l if abs(twist_l) >= abs(twist_r) else twist_r     # the grip twisted furthest wins
        pitch = deadzone(clamp(tw, -1, 1), c["PITCH_DEADZONE"])
        pitch = expo(-pitch if c["INVERT_PITCH"] else pitch, c["PITCH_EXPO"])
        return {"thrust": thrust, "brake": brake, "yaw": yaw, "pitch": pitch, "ab": ab}


def selftest():
    m = Mixer(read_config())
    f, b = m.c["lever_gate"], m.c["lever_back"]     # f = full thrust (the gate)
    stop = m.c["lever_fwd"]
    cases = [
        ("idle", (0, 0, 0, 0), dict(thrust=0, brake=0, yaw=0, pitch=0)),
        ("full thrust", (f, f, 0, 0), dict(thrust=1, brake=0, yaw=0)),
        ("both levers back", (-b, -b, 0, 0), dict(thrust=0, brake=1 if m.c["LEVER_BRAKE_ENABLED"] else 0, yaw=0)),
        ("left ahead -> turn right", (f, 0, 0, 0), dict(thrust=1, yaw=1)),
        ("right ahead -> turn left", (0, f, 0, 0), dict(thrust=1, yaw=-1)),
        ("one back, one forward = hard turn, no brake", (-b, f, 0, 0), dict(brake=0, yaw=-1)),
        ("grips rolled forward", (0, 0, 1, 1), dict(pitch=-1 if m.c["INVERT_PITCH"] else 1)),
        ("furthest grip wins", (0, 0, 0.3, -1), dict(pitch=1 if m.c["INVERT_PITCH"] else -1)),
        ("one grip alone gives full pitch", (0, 0, 1, 0), dict(pitch=-1 if m.c["INVERT_PITCH"] else 1)),
        ("a gap inside YAW_DEADZONE flies straight", (30, 30 - 0.9 * m.c["YAW_DEADZONE"] * (f - m.c["LEVER_IDLE_DEADZONE_DEG"]) / m.c["YAW_GAIN"], 0, 0),
         dict(yaw=0)),
        ("inside the idle click = nothing", (0.9 * m.c["LEVER_IDLE_DEADZONE_DEG"], -0.9 * m.c["LEVER_IDLE_DEADZONE_DEG"], 0, 0),
         dict(thrust=0, brake=0, yaw=0)),
        ("resting on the gate: full thrust, no afterburner", (f, f, 0, 0), dict(thrust=1, ab=False)),
        ("one lever through the gate: afterburner only if AB_NEED_BOTH is off", (stop, f, 0, 0),
         dict(thrust=1, ab=not m.c["AB_NEED_BOTH"])),
        ("both levers through the gate: afterburner, straight", (stop, stop, 0, 0), dict(thrust=1, yaw=0, ab=True)),
    ]
    # 5 deg apart must steer the same whether the gap is in thrust or in brake
    sym = [("yaw symmetric across idle", m.mix(0, -6, 0, 0)["yaw"], -m.mix(0, 6, 0, 0)["yaw"]),
           ("6 deg apart: same yaw in thrust and in brake", m.mix(30, 24, 0, 0)["yaw"], m.mix(-3, -9, 0, 0)["yaw"]),
           ("6 deg apart: same yaw in the afterburner zone", m.mix(30, 24, 0, 0)["yaw"], m.mix(stop, stop - 6, 0, 0)["yaw"])]
    ok = True
    for name, args, want in cases:
        m.through, m.ab_was, m.ab_on, m.ab_latched = [False, False], False, False, False
        got = m.mix(*args)
        bad = {k: round(got[k], 3) for k, v in want.items() if abs(got[k] - v) > 1e-3}
        ok &= not bad
        print(("PASS " if not bad else "FAIL ") + name + ("" if not bad else f"  got {bad}"))
    for name, got, want in sym:
        good = got > 0.05 and abs(got - want) < 1e-3
        ok &= good
        print(("PASS " if good else "FAIL ") + name + ("" if good else f"  got {got:.3f} vs {want:.3f}"))
    if m.c["AB_MODE"] == "LATCH":
        # through the gate -> on; back under the gate and steering -> still on; one lever back -> still on;
        # both pulled back -> off
        m = Mixer(m.c)
        seq = [((stop, stop), True), ((30, 20), True), ((-b, 10), True), ((-b, -b), False), ((10, 10), False)]
        got = [m.mix(l, r, 0, 0)["ab"] for (l, r), _ in seq]
        good = got == [w for _, w in seq]
        ok &= good
        print(("PASS " if good else "FAIL ") + "afterburner latch: on through the gate, off with both levers back"
              + ("" if good else f"  got {got}"))
    if m.c["AB_MODE"] == "ZONE":
        # both through -> on; one back under the gate -> still on; both under -> off;
        # one alone through -> still off; both through again -> on
        m = Mixer(m.c)
        seq = [((stop, stop), True), ((30, stop), True), ((30, 20), False), ((stop, 20), False), ((stop, stop), True)]
        got = [m.mix(l, r, 0, 0)["ab"] for (l, r), _ in seq]
        good = got == [w for _, w in seq]
        ok &= good
        print(("PASS " if good else "FAIL ") + "afterburner zone: on with both through, off once both are back under the gate"
              + ("" if good else f"  got {got}"))
    return 0 if ok else 1


# --------------------------------------------------------------- outputs ---
class VirtualPad:
    def __init__(self):
        import vgamepad as vg
        self.vg = vg
        self.pad = vg.VX360Gamepad()
        self.rumble = (0, 0)
        self.lock = threading.Lock()
        self.pad.register_notification(callback_function=self._on_rumble)
        B = vg.XUSB_BUTTON
        self.map = {
            "boost": B.XUSB_GAMEPAD_A, "drift": B.XUSB_GAMEPAD_X, "ability": B.XUSB_GAMEPAD_LEFT_SHOULDER,
            "arm": B.XUSB_GAMEPAD_RIGHT_THUMB, "start": B.XUSB_GAMEPAD_START,
            "circle": B.XUSB_GAMEPAD_B, "view": B.XUSB_GAMEPAD_A, "up": B.XUSB_GAMEPAD_DPAD_UP,
            "down": B.XUSB_GAMEPAD_DPAD_DOWN, "left": B.XUSB_GAMEPAD_DPAD_LEFT, "right": B.XUSB_GAMEPAD_DPAD_RIGHT,
        }

    def _on_rumble(self, client, target, large_motor, small_motor, led_number, user_data):
        with self.lock:
            self.rumble = (large_motor, small_motor)

    def send(self, out, buttons):
        p = self.pad
        p.right_trigger_float(value_float=out["thrust"])
        p.left_trigger_float(value_float=out["brake"])
        p.left_joystick_float(x_value_float=out["yaw"], y_value_float=out["pitch"])
        held = {btn for name, btn in self.map.items() if buttons.get(name)}   # several names can share one button
        for btn in set(self.map.values()):
            (p.press_button if btn in held else p.release_button)(button=btn)
        p.update()

    def close(self):
        """Unplug the virtual pad (the game sees it disconnect)."""
        import gc
        try:
            self.pad.reset()
            self.pad.update()
            self.pad.unregister_notification()
        except Exception:
            pass
        del self.pad
        gc.collect()

    def neutral(self):
        self.pad.reset()
        self.pad.update()

    def send_firmware(self, sample):
        """Forward the debug firmware's already-mixed Xbox output verbatim."""
        p, B = self.pad, self.vg.XUSB_BUTTON
        p.right_trigger_float(value_float=clamp(sample["thrust"], 0, 1))
        p.left_trigger_float(value_float=clamp(sample["brake"], 0, 1))
        p.left_joystick_float(x_value_float=clamp(sample["yaw"], -1, 1),
                              y_value_float=clamp(sample["pitch"], -1, 1))
        mask = sample["out"]
        outputs = {
            1: B.XUSB_GAMEPAD_A, 2: B.XUSB_GAMEPAD_B, 3: B.XUSB_GAMEPAD_X, 4: B.XUSB_GAMEPAD_Y,
            5: B.XUSB_GAMEPAD_LEFT_SHOULDER, 6: B.XUSB_GAMEPAD_RIGHT_SHOULDER,
            8: B.XUSB_GAMEPAD_START,
            9: B.XUSB_GAMEPAD_LEFT_THUMB, 10: B.XUSB_GAMEPAD_RIGHT_THUMB,
            11: B.XUSB_GAMEPAD_DPAD_UP, 12: B.XUSB_GAMEPAD_DPAD_DOWN,
            13: B.XUSB_GAMEPAD_DPAD_LEFT, 14: B.XUSB_GAMEPAD_DPAD_RIGHT,
        }
        # VIEW = A for as long as it is held (2026-11-01). Read from the raw button
        # string, not the firmware's 80 ms tap pulse (bit 7), which the game missed.
        # The latched afterburner also holds A, so a VIEW press first lets A go for
        # 60 ms: the game needs a fresh press, not an A that was already down.
        held = {button for bit, button in outputs.items() if mask & (1 << bit)}
        view = sample.get("btn", "")[VIEW_BTN:VIEW_BTN + 1] == "1"
        now = time.monotonic()
        if view and not getattr(self, "view_was", False):
            self.view_gap_until = now + 0.06
        self.view_was = view
        if view:
            held.add(B.XUSB_GAMEPAD_A)
        if now < getattr(self, "view_gap_until", 0.0):
            held.discard(B.XUSB_GAMEPAD_A)
        p.release_button(button=B.XUSB_GAMEPAD_BACK)
        for button in outputs.values():
            (p.press_button if button in held else p.release_button)(button=button)
        rx = float(bool(mask & (1 << 18))) - float(bool(mask & (1 << 17)))
        ry = float(bool(mask & (1 << 15))) - float(bool(mask & (1 << 16)))
        p.right_joystick_float(x_value_float=rx, y_value_float=ry)
        p.update()


class SerialInput:
    """Reads the current debug firmware and exposes its latest mixed pad state."""

    LINE = re.compile(
        r"raw L/R/tL/tR/ped ([-\d ]+)\| deg (\S+) (\S+) \| thrust (\S+) brake (\S+) "
        r"yaw (\S+) pitch (\S+)( AFTERBURNER)? \| btn ([01]+) out 0x([0-9A-Fa-f]+)"
    )

    def __init__(self, port):
        import serial
        self.serial = serial.Serial(port, 115200, timeout=0)
        self.port, self.buf, self.latest, self.seen = port, b"", None, 0.0
        self.lines = []                                   # every parsed line since the last take_lines()
        self.caldump = None                               # (file id, board id) from the last [CALDUMP]
        self.name = f"PodWheel serial {port}"

    def read(self):
        waiting = self.serial.in_waiting
        if waiting:
            self.buf += self.serial.read(waiting)
            lines = self.buf.split(b"\n")
            self.buf = lines.pop()
            for raw in lines:
                line = raw.decode("utf-8", "replace").strip()
                m = self.LINE.search(line)
                if not m:
                    d = re.search(r"\[CALDUMP\] file (\d+) board (\d+)", line)
                    if d:
                        self.caldump = (int(d.group(1)), int(d.group(2)))
                    continue
                g = m.groups()
                self.latest = {
                    "raw": [int(v) for v in g[0].split()],
                    "lever_l": float(g[1]), "lever_r": float(g[2]),
                    "thrust": float(g[3]), "brake": float(g[4]),
                    "yaw": float(g[5]), "pitch": float(g[6]),
                    "ab": bool(g[7]), "btn": g[8], "out": int(g[9], 16),
                }
                self.lines.append(dict(self.latest, t=round(time.time(), 3)))
                self.seen = time.monotonic()
        return self.latest if self.latest and time.monotonic() - self.seen < 0.5 else None

    def write(self, data):
        self.serial.write(data)

    def take_lines(self):
        out, self.lines = self.lines, []
        return out

    def close(self):
        self.serial.close()


# ---------------------------------------------------------------- inputs ---
class PadInput:
    """A physical controller read through SDL's game-controller layer (DualSense, DualShock, ...)."""

    def __init__(self, pygame, allow_xbox=False):
        from pygame._sdl2 import controller
        self.pg, self.ctl, self.allow_xbox = pygame, controller, allow_xbox
        controller.init()
        self.dev = None
        self.name = "none"
        self.scan()

    def candidates(self):
        found = []
        for i in range(self.ctl.get_count()):
            if not self.ctl.is_controller(i):
                continue
            try:
                name = self.ctl.Controller(i).name or f"controller {i}"
            except Exception:
                continue
            # our own virtual pad shows up as an Xbox 360 controller - never read it back
            if "xbox 360" in name.lower() and not self.allow_xbox:
                continue
            found.append((i, name))
        return found

    def scan(self, step=0):
        found = self.candidates()
        if not found:
            self.dev, self.name = None, "no gamepad found"
            return
        idx = 0
        if self.dev is not None and step:
            names = [n for _, n in found]
            idx = (names.index(self.name) + step) % len(found) if self.name in names else 0
        i, self.name = found[idx]
        self.dev = self.ctl.Controller(i)

    def read(self, cfg):
        if self.dev is None:
            return None
        pg, d = self.pg, self.dev
        try:
            ax = lambda a: d.get_axis(a) / 32767.0
            bt = lambda b: bool(d.get_button(b))
            ly, ry = -ax(pg.CONTROLLER_AXIS_LEFTY), -ax(pg.CONTROLLER_AXIS_RIGHTY)
            lt, rt = ax(pg.CONTROLLER_AXIS_TRIGGERLEFT), ax(pg.CONTROLLER_AXIS_TRIGGERRIGHT)
        except Exception:
            self.dev, self.name = None, "gamepad disconnected"
            return None
        g, f = cfg["lever_gate"], cfg["lever_fwd"]
        # stick: 0..85 % = idle..gate, the last 15 % = through the gate (afterburner)
        to_deg = lambda v: (v / 0.85 * g if v <= 0.85 else g + (v - 0.85) / 0.15 * (f - g)) if v >= 0 else v * cfg["lever_back"]
        return {
            "lever_l": to_deg(deadzone(clamp(ly, -1, 1), 0.06)),
            "lever_r": to_deg(deadzone(clamp(ry, -1, 1), 0.06)),
            "twist": clamp(rt - lt, -1, 1),            # R2 rolls the grips forward (nose down), L2 back
            "buttons": {
                "boost": bt(pg.CONTROLLER_BUTTON_A) or bt(pg.CONTROLLER_BUTTON_Y),   # Y = the right-grip trigger
                "drift": bt(pg.CONTROLLER_BUTTON_X), "ability": bt(pg.CONTROLLER_BUTTON_LEFTSHOULDER),
                "arm": bt(pg.CONTROLLER_BUTTON_RIGHTSTICK) or bt(pg.CONTROLLER_BUTTON_RIGHTSHOULDER),
                "start": bt(pg.CONTROLLER_BUTTON_START), "circle": bt(pg.CONTROLLER_BUTTON_B),
                "view": bt(pg.CONTROLLER_BUTTON_BACK), "up": bt(pg.CONTROLLER_BUTTON_DPAD_UP),
                "down": bt(pg.CONTROLLER_BUTTON_DPAD_DOWN), "left": bt(pg.CONTROLLER_BUTTON_DPAD_LEFT),
                "right": bt(pg.CONTROLLER_BUTTON_DPAD_RIGHT),
            },
        }

    def rumble(self, large, small):
        if self.dev is not None:
            try:
                self.dev.rumble(large / 255.0, small / 255.0, 120)
            except Exception:
                pass


# ---------------------------------------------------------------- tuning ---
# Steering sliders: (config.h name, label, min, max, format). They change the mix live and
# "Save to config.h" writes them back, so the next firmware build carries them.
TUNE = [
    ("YAW_GAIN", "gain", 0.5, 3.0, "{:.2f}"),
    ("YAW_DEADZONE", "deadzone", 0.0, 0.20, "{:.2f}"),
    ("YAW_EXPO", "expo (soft centre)", 0.0, 1.0, "{:.2f}"),
    ("YAW_MIN_OUT", "game deadzone jump (min output)", 0.0, 0.40, "{:.2f}"),
    ("YAW_SMOOTH_MS", "smoothing ms", 0.0, 150.0, "{:.0f}"),
    ("LEVER_IDLE_DEADZONE_DEG", "idle dead band (deg, each lever)", 0.0, 3.0, "{:.1f}"),
]
CONFIG_H = os.path.join(ROOT, "firmware", "PodWheel", "config.h")


def save_tuning(cfg):
    """Write the slider values into config.h (the comments stay)."""
    src = open(CONFIG_H, encoding="utf-8").read()
    for name, _, _, _, fmt in TUNE:
        val = f"{cfg[name]:.1f}" if name in ("YAW_SMOOTH_MS", "LEVER_IDLE_DEADZONE_DEG") else fmt.format(cfg[name])
        src, n = re.subn(rf"(const\s+float\s+{name}\s*=\s*)[-\d.]+f", lambda m: m.group(1) + val + "f", src)
        if n != 1:
            raise ValueError(f"{name} not found in config.h")
    with open(CONFIG_H, "w", encoding="utf-8", newline="") as f:
        f.write(src)


class SessionLog:
    """tools/virtual/logs/<date_time>.jsonl, one JSON object per line: the session's settings,
    every slider change / save / reset / mark (M key), and the levers + what the game got at 20 Hz."""

    def __init__(self):
        d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "logs")
        os.makedirs(d, exist_ok=True)
        self.path = os.path.join(d, time.strftime("%Y-%m-%d_%H%M%S") + ".jsonl")
        self.f = open(self.path, "a", encoding="utf-8")
        self.last_sample = 0.0

    def write(self, kind, **data):
        self.f.write(json.dumps({"ts": round(time.time(), 3), "kind": kind, **data}) + "\n")
        self.f.flush()

    def close(self):
        self.f.close()


def tune_values(cfg):
    return {k: cfg[k] for k, *_ in TUNE}


# ------------------------------------------------------------------- app ---
KEYS_HELP = [
    ("W / S", "left lever"), ("I / K", "right lever"), ("PgUp / PgDn", "both levers"), ("X", "levers to idle"),
    ("Z / C", "grips back / fwd"), ("Space", "boost"), ("L-Shift", "drift"), ("Q", "ability"),
    ("B", "arm Bluejet"), ("E", "boost (trigger)"), ("Arrows", "D-pad"), ("Enter", "options"),
    ("Backspace", "circle"), ("Tab", "create"), ("J", "next gamepad"), ("M", "mark in the log"), ("Esc", "quit"),
]

COL = {
    "bg": (13, 17, 22), "panel": (20, 26, 33), "line": (38, 48, 59), "ink": (236, 230, 220),
    "muted": (154, 163, 173), "bone": (214, 193, 156), "red": (224, 68, 47), "green": (110, 200, 140),
    "blue": (90, 170, 230),
}


class HidHide:
    """Hides PlayStation controllers from games while this tool runs, so the game
    sees only the virtual PodWheel. This tool stays allowed to read them.
    Everything it changes is undone on exit; a state file covers crashes."""

    CLI = "C:/Program Files/Nefarius Software Solutions/HidHide/x64/HidHideCLI.exe"
    SONY = ("VID_054C", "VID&0002054C")            # USB and Bluetooth vendor IDs
    STATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".hidhide_state.json")

    def __init__(self):
        self.available = os.path.exists(self.CLI)
        self.active = False
        self.msg = "" if self.available else "HidHide not installed: the game may also read your DualSense"

    def _run(self, *args):
        flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
        return subprocess.run([self.CLI, *args], capture_output=True, text=True, timeout=15, creationflags=flags).stdout

    def start(self):
        if not self.available:
            return
        try:
            self.restore()                                    # leftovers from a crashed session
            args = []
            for exe in {sys.executable, getattr(sys, "_base_executable", sys.executable)}:
                args += ["--app-reg", os.path.abspath(exe)]
            groups = json.loads(self._run("--dev-all") or "[]")
            sony = sorted({d["deviceInstancePath"] for g in groups for d in g.get("devices", [])
                           if any(v in d.get("deviceInstancePath", "").upper() for v in self.SONY)})
            already = set(re.findall(r'"([^"]+)"', self._run("--dev-list")))
            new = [p for p in sony if p not in already]
            for path in new:
                args += ["--dev-hide", path]
            was_cloaked = "--cloak-on" in self._run("--cloak-state")
            self._run(*args, "--cloak-on")
            with open(self.STATE, "w", encoding="utf-8") as f:
                json.dump({"hidden": new, "was_cloaked": was_cloaked}, f)
            self.active = True
            self.msg = ("DualSense hidden from games (only this tool sees it)" if sony
                        else "HidHide ready, but no PlayStation controller is known yet")
        except Exception as e:
            self.msg = f"HidHide error: {e}"

    def restore(self):
        if not (self.available and os.path.exists(self.STATE)):
            return
        try:
            with open(self.STATE, encoding="utf-8") as f:
                st = json.load(f)
            args = []
            for path in st.get("hidden", []):
                args += ["--dev-unhide", path]
            if not st.get("was_cloaked"):
                args.append("--cloak-off")
            if args:
                self._run(*args)
            os.remove(self.STATE)
            self.active = False
        except Exception as e:
            print("HidHide restore failed:", e)


class App:
    W, H = 1360, 640
    MAIN_W = 1040                                         # the original layout; the tuning panel sits right of it

    def __init__(self, args):
        import pygame
        self.pg = pygame
        pygame.init()
        pygame.display.set_caption("PodWheel virtual controller")
        self.screen = pygame.display.set_mode((self.W, self.H))
        self.font = pygame.font.SysFont("consolas,menlo,dejavusansmono", 15)
        self.small = pygame.font.SysFont("consolas,menlo,dejavusansmono", 13)
        self.big = pygame.font.SysFont("bahnschrift,arialnarrow,arial", 30, bold=True)
        self.cfg = read_config()
        self.mixer = Mixer(self.cfg)
        self.hid = HidHide()
        if not args.no_hidhide and not args.serial:
            self.hid.start()
            atexit.register(self.hid.restore)            # also on Ctrl+C / errors
        self.inp = PadInput(pygame, args.allow_xbox)      # enumerate real pads BEFORE creating ours
        self.serial = SerialInput(args.serial) if args.serial else None
        self.vpad, self.vpad_err = None, ""
        if not args.no_pad:
            try:
                self.vpad = VirtualPad()
            except Exception as e:                        # ViGEmBus missing, etc.
                self.vpad_err = str(e) or e.__class__.__name__
        self.kb = {"lever_l": 0.0, "lever_r": 0.0}
        self.drag = None
        self.state = {"lever_l": 0.0, "lever_r": 0.0, "twist": 0.0}
        self.buttons = {}
        self.out = self.mixer.mix(0, 0, 0, 0)
        self.yaw_f = self.yaw_raw = 0.0                   # yaw after / before the YAW_SMOOTH_MS low-pass
        self.saved_cfg = {k: self.cfg[k] for k, *_ in TUNE}
        self.tune_drag = None
        self.tune_msg = ""
        self.marks = 0
        self.raw = None                                   # last raw pots from the board
        self.rec = None                                   # list of samples while recording
        self.rec_started = 0.0
        self.comment = None                               # text being typed after Stop recording
        self.acal = None                                  # free-move calibration being recorded
        self.probe = None                                 # game deadzone probe: {"t0", "dir"}
        self.on_top = False
        self.set_on_top(True)                             # stays over the game; button to turn it off
        self.acal_result = None                           # {"lever_L": analyze(), "lever_R": ...} to confirm
        self.flash = None                                 # {"msg", "state": run|ok|error, "until"}
        self.log = SessionLog()
        self.log.write("session_start", input=self.serial.name if self.serial else self.inp.name,
                       tune=tune_values(self.cfg),
                       config={k: self.cfg[k] for k in ("AB_MODE", "AB_NEED_BOTH", "AB_ON_DEG", "AB_OFF_DEG", "THRUST_MODE",
                                                        "LEVER_IDLE_DEADZONE_DEG", "lever_fwd", "lever_gate", "lever_back")})
        print(f"log: {self.log.path}")

    # ---------------------------------------------------------- input --
    def keyboard(self, dt):
        pg, k = self.pg, self.pg.key.get_pressed()
        rate = 90.0 * dt                                  # deg/s - keyboard levers stay where you leave them
        f, b = self.cfg["lever_fwd"], self.cfg["lever_back"]
        for lever, up, down in (("lever_l", pg.K_w, pg.K_s), ("lever_r", pg.K_i, pg.K_k)):
            d = (k[up] or k[pg.K_PAGEUP]) - (k[down] or k[pg.K_PAGEDOWN])
            self.kb[lever] = clamp(self.kb[lever] + d * rate, -b, f)
        if k[pg.K_x]:
            self.kb["lever_l"] = self.kb["lever_r"] = 0.0
        twist = (k[pg.K_c] - k[pg.K_z]) * 1.0
        buttons = {
            "boost": k[pg.K_SPACE] or k[pg.K_e], "drift": k[pg.K_LSHIFT], "ability": k[pg.K_q],
            "arm": k[pg.K_b], "start": k[pg.K_RETURN], "circle": k[pg.K_BACKSPACE], "view": k[pg.K_TAB],
            "up": k[pg.K_UP], "down": k[pg.K_DOWN], "left": k[pg.K_LEFT], "right": k[pg.K_RIGHT],
        }
        return twist, {n: bool(v) for n, v in buttons.items()}

    def mouse_lever(self, pos):
        for lever, (cx, cy) in self.pivots().items():
            if abs(pos[0] - cx) < 150 and cy - 200 < pos[1] < cy + 40:
                ang = math.degrees(math.atan2(pos[0] - cx, cy - pos[1]))
                self.kb[lever] = clamp(ang, -self.cfg["lever_back"], self.cfg["lever_fwd"])
                return lever
        return None

    def smooth_yaw(self, yaw, dt):
        self.yaw_raw = yaw
        tau = self.cfg["YAW_SMOOTH_MS"] / 1000.0
        self.yaw_f = yaw if tau <= 0 else self.yaw_f + (yaw - self.yaw_f) * (1 - math.exp(-dt / tau))
        return self.yaw_f

    def update(self, dt):
        self.update_inner(dt)
        now = time.monotonic()
        if now - self.log.last_sample >= 0.05:
            self.log.last_sample = now
            o = self.out
            self.log.write("sample", lever_l=round(self.state["lever_l"], 1), lever_r=round(self.state["lever_r"], 1),
                           thrust=round(o["thrust"], 3), brake=round(o["brake"], 3), yaw=round(o["yaw"], 3),
                           yaw_raw=round(self.yaw_raw, 3), pitch=round(o["pitch"], 3), ab=bool(o["ab"]),
                           btn=[k for k, v in self.buttons.items() if v])

    def update_inner(self, dt):
        if self.flash and self.flash["state"] == "run" and self.flash.get("port_closed"):
            if self.vpad:
                self.vpad.neutral()
            return
        if self.serial:
            sample = self.serial.read()
            if not sample:
                self.out = {"thrust": 0.0, "brake": 0.0, "yaw": 0.0, "pitch": 0.0, "ab": False}
                self.buttons = {}
                if self.vpad:
                    self.vpad.neutral()
                return
            self.state.update(lever_l=sample["lever_l"], lever_r=sample["lever_r"], twist=0.0)
            self.raw = sample["raw"]
            self.out = {k: sample[k] for k in ("thrust", "brake", "yaw", "pitch")}
            # yaw is mixed again here from the lever angles, with the sliders' values
            yaw = self.mixer.mix(sample["lever_l"], sample["lever_r"], 0, 0)["yaw"]
            sample = dict(sample, yaw=self.probe_yaw() if self.probe else self.smooth_yaw(yaw, dt))
            self.out["yaw"] = sample["yaw"]
            self.out["ab"] = sample["ab"]
            mask = sample["out"]
            self.buttons = {"boost": bool(mask & (1 << 1)), "drift": bool(mask & (1 << 3)),
                            "ability": bool(mask & (1 << 5)), "arm": bool(mask & (1 << 10)),
                            "start": bool(mask & (1 << 8)), "circle": bool(mask & (1 << 2)),
                            "view": sample["btn"][VIEW_BTN:VIEW_BTN + 1] == "1", "up": bool(mask & (1 << 11)),
                            "down": bool(mask & (1 << 12)), "left": bool(mask & (1 << 13)),
                            "right": bool(mask & (1 << 14))}
            if self.vpad:
                self.vpad.send_firmware(sample)
            lines = self.serial.take_lines()
            if self.acal is not None:
                for ln in lines:
                    self.acal["ts"].append(ln["t"])
                    self.acal["L"].append(ln["raw"][0])
                    self.acal["R"].append(ln["raw"][1])
            if self.rec is not None:                      # every board line (100 Hz) + what the game got
                for ln in lines:
                    self.rec.append({"t": ln["t"], "raw": ln["raw"], "deg": [ln["lever_l"], ln["lever_r"]],
                                     "fw": {k: ln[k] for k in ("thrust", "brake", "yaw", "ab")},
                                     "yaw_pc": round(self.out["yaw"], 4), "yaw_pc_raw": round(self.yaw_raw, 4)})
            return
        twist_kb, btn_kb = self.keyboard(dt)
        pad = self.inp.read(self.cfg)
        f, b = self.cfg["lever_fwd"], self.cfg["lever_back"]
        if pad:
            self.state["lever_l"] = clamp(self.kb["lever_l"] + pad["lever_l"], -b, f)
            self.state["lever_r"] = clamp(self.kb["lever_r"] + pad["lever_r"], -b, f)
            self.state["twist"] = clamp(twist_kb + pad["twist"], -1, 1)
            self.buttons = {n: btn_kb[n] or pad["buttons"][n] for n in btn_kb}
        else:
            self.state.update(lever_l=self.kb["lever_l"], lever_r=self.kb["lever_r"], twist=twist_kb)
            self.buttons = btn_kb
        t = self.state["twist"]
        self.out = self.mixer.mix(self.state["lever_l"], self.state["lever_r"], t, t)
        self.out["yaw"] = self.probe_yaw() if self.probe else self.smooth_yaw(self.out["yaw"], dt)
        if self.out["ab"]:
            self.buttons = dict(self.buttons, boost=True)
        if self.vpad:
            self.vpad.send(self.out, self.buttons)
            with self.vpad.lock:
                large, small = self.vpad.rumble
            self.inp.rumble(large, small)

    # ---------------------------------------------------------- draw ---
    def pivots(self):
        return {"lever_l": (175, 430), "lever_r": (self.MAIN_W - 175, 430)}

    def text(self, s, pos, color="ink", font=None, anchor="topleft"):
        surf = (font or self.font).render(s, True, COL[color])
        rect = surf.get_rect(**{anchor: pos})
        self.screen.blit(surf, rect)
        return rect

    def draw_lever(self, lever, title):
        pg, scr = self.pg, self.screen
        cx, cy = self.pivots()[lever]
        f, b = self.cfg["lever_fwd"], self.cfg["lever_back"]
        L = 150
        pg.draw.rect(scr, COL["panel"], (cx - 160, 70, 320, 420), border_radius=6)
        self.text(title, (cx, 82), "muted", self.small, "midtop")
        g = self.cfg["lever_gate"]
        # travel arc: brake zone red, thrust zone bone, afterburner blue
        for a0, a1, col in ((-b, 0, "red"), (0, g, "bone"), (g, f, "blue")):
            pts = [(cx + (L + 14) * math.sin(math.radians(a)), cy - (L + 14) * math.cos(math.radians(a)))
                   for a in [a0 + (a1 - a0) * i / 24 for i in range(25)]]
            pg.draw.lines(scr, COL[col], False, pts, 4)
        for a, lab in ((-b, f"-{b:.0f}"), (0, "idle"), (g, "gate"), (f, "AB")):
            x = cx + (L + 32) * math.sin(math.radians(a))
            y = cy - (L + 32) * math.cos(math.radians(a))
            self.text(lab, (x, y), "muted", self.small, "center")
        ang = math.radians(self.state[lever])
        tip = (cx + L * math.sin(ang), cy - L * math.cos(ang))
        pg.draw.line(scr, COL["bone"], (cx, cy), tip, 14)
        pg.draw.circle(scr, COL["line"], (cx, cy), 22)
        pg.draw.circle(scr, COL["muted"], (cx, cy), 10)
        # grip, seen end-on, with its twist mark
        pg.draw.circle(scr, (40, 44, 50), (int(tip[0]), int(tip[1])), 24)
        tw = math.radians(self.state["twist"] * 27 + 0)
        mark = (tip[0] + 20 * math.sin(tw), tip[1] - 20 * math.cos(tw))
        pg.draw.line(scr, COL["red"], tip, mark, 3)
        self.text(f"{self.state[lever]:+5.1f} deg", (cx, cy + 34), "ink", self.font, "midtop")
        if self.raw:
            self.text(f"raw {self.raw[0 if lever == 'lever_l' else 1]}", (cx, cy + 54), "bone", self.font, "midtop")

    def bar(self, label, value, y, centered=False):
        pg, scr = self.pg, self.screen
        x0, w = 380, 280
        self.text(label, (x0, y), "muted", self.small)
        r = pg.Rect(x0, y + 18, w, 10)
        pg.draw.rect(scr, COL["line"], r, border_radius=2)
        if centered:
            mid = x0 + w // 2
            span = int(abs(value) * w / 2)
            pg.draw.rect(scr, COL["bone"], (mid if value >= 0 else mid - span, y + 18, span, 10), border_radius=2)
            pg.draw.line(scr, COL["muted"], (mid, y + 14), (mid, y + 32))
            self.text(f"{value:+.2f}", (x0 + w + 12, y + 14), "ink")
        else:
            pg.draw.rect(scr, COL["bone"], (x0, y + 18, int(value * w), 10), border_radius=2)
            self.text(f"{value * 100:3.0f}%", (x0 + w + 12, y + 14), "ink")

    # ---------------------------------------------------------- tuning panel --
    TX, TW = 1040, 300                                    # panel x, width

    def tune_track(self, i):
        return self.pg.Rect(self.TX + 20, 122 + i * 40, self.TW - 50, 8)

    PROBE_RATE = 0.02                                     # yaw per second: 0 -> 0.5 in 25 s

    def probe_key(self):
        """F8 pressed anywhere (the game has the focus, not this window)."""
        try:
            import ctypes
            return bool(ctypes.windll.user32.GetAsyncKeyState(0x77) & 0x8000)
        except Exception:
            return False

    def probe_yaw(self):
        # stop on F8 anywhere, or any PodWheel button (the game may swallow the keyboard)
        pressed = any(self.buttons.values()) if self.buttons else False
        if time.monotonic() - self.probe["t0"] > 0.3 and (self.probe_key() or (pressed and not self.probe.get("held"))):
            v = min(0.5, (time.monotonic() - self.probe["t0"]) * self.PROBE_RATE)
            self.probe_stop(v)
            return 0.0
        v = min(0.5, (time.monotonic() - self.probe["t0"]) * self.PROBE_RATE)
        self.probe["held"] = any(self.buttons.values()) if self.buttons else False
        if v >= 0.5:
            self.probe_stop(None)
            self.tune_msg = "probe reached 0.50, no F8 / button seen: nothing set"
        return v * self.probe["dir"] if self.probe else 0.0

    def probe_start(self):
        if self.probe or self.acal is not None:
            return
        self.probe = {"t0": time.monotonic(), "dir": 1}
        self.log.write("probe_start")

    def probe_stop(self, value):
        self.probe = None
        if value is None:
            self.tune_msg = "probe stopped: nothing set"
            self.log.write("probe_cancel")
            return
        self.cfg["YAW_MIN_OUT"] = round(max(0.0, value - 0.01), 2)   # just under where it started turning
        self.tune_msg = f"game deadzone ~{value:.2f}: min output set to {self.cfg['YAW_MIN_OUT']:.2f}"
        self.log.write("probe_found", value=round(value, 3), tune=tune_values(self.cfg))

    def tune_buttons(self):
        return {"save": self.pg.Rect(self.TX + 20, 470, 150, 30), "reset": self.pg.Rect(self.TX + 180, 470, 90, 30),
                "probe": self.pg.Rect(self.TX + 20, 530, 270, 30)}

    def tune_hit(self, pos):
        for i in range(len(TUNE)):
            if self.tune_track(i).inflate(16, 24).collidepoint(pos):
                return i
        return None

    def tune_set(self, i, x):
        name, _, lo, hi, _ = TUNE[i]
        r = self.tune_track(i)
        v = lo + clamp((x - r.left) / r.width, 0, 1) * (hi - lo)
        step = {"YAW_SMOOTH_MS": 1.0, "LEVER_IDLE_DEADZONE_DEG": 0.1}.get(name, 0.01)
        self.cfg[name] = round(round(v / step) * step, 2)
        self.tune_msg = ""

    def tune_click(self, pos):
        b = self.tune_buttons()
        if b["save"].collidepoint(pos):
            try:
                save_tuning(self.cfg)
                self.saved_cfg = {k: self.cfg[k] for k, *_ in TUNE}
                self.tune_msg = "saved: flash the firmware to put it in the board"
                self.log.write("tune_saved", tune=tune_values(self.cfg))
            except Exception as e:
                self.tune_msg = f"save failed: {e}"
            return True
        if b["probe"].collidepoint(pos):
            self.probe_stop(None) if self.probe else self.probe_start()
            return True
        if b["reset"].collidepoint(pos):
            self.cfg.update(self.saved_cfg)
            self.tune_msg = "back to the config.h values"
            self.log.write("tune_reset", tune=tune_values(self.cfg))
            return True
        return False

    # ---------------------------------------------------------- always on top --
    def ontop_button(self):
        return self.pg.Rect(self.W - 660, 16, 170, 34)

    def set_on_top(self, on):
        try:
            import ctypes
            hwnd = self.pg.display.get_wm_info()["window"]
            HWND_TOPMOST, HWND_NOTOPMOST, SWP_NOMOVE, SWP_NOSIZE = -1, -2, 0x0002, 0x0001
            ctypes.windll.user32.SetWindowPos(hwnd, HWND_TOPMOST if on else HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE)
            self.on_top = on
        except Exception:
            self.on_top = False

    # ---------------------------------------------------------- virtual pad --
    def vpad_button(self):
        return self.pg.Rect(self.W - 480, 16, 170, 34)

    def vpad_toggle(self):
        if self.vpad:
            self.vpad.close()
            self.vpad, self.vpad_err = None, "disconnected"
            self.log.write("vpad", state="disconnected")
        else:
            try:
                self.vpad, self.vpad_err = VirtualPad(), ""
                self.log.write("vpad", state="connected")
            except Exception as e:
                self.vpad_err = str(e) or e.__class__.__name__
                self.log.write("vpad", state="error", error=self.vpad_err)

    # ---------------------------------------------------------- calibration --
    def acal_button(self):
        return self.pg.Rect(400, 16, 210, 34)

    def acal_toggle(self):
        if not self.serial or self.acal_result or (self.flash and self.flash["state"] == "run"):
            return
        if self.acal is None:
            self.acal = {"t0": time.monotonic(), "ts": [], "L": [], "R": []}
            self.serial.take_lines()
            self.log.write("autocal_start")
        else:
            a, self.acal = self.acal, None
            self.acal_result = {"lever_L": autocal.analyze(a["ts"], a["L"]), "lever_R": autocal.analyze(a["ts"], a["R"])}
            self.log.write("autocal_done", seconds=round(time.monotonic() - a["t0"], 1), samples=len(a["ts"]),
                           result={k: {f: v.get(f) for f in ("lo", "mid", "hi", "gate", "deg", "warn", "pauses")}
                                   for k, v in self.acal_result.items()})

    def acal_buttons(self):
        cx, y = self.W // 2, self.H // 2 + 150
        return {"save": self.pg.Rect(cx - 280, y, 200, 36), "redo": self.pg.Rect(cx - 60, y, 140, 36),
                "cancel": self.pg.Rect(cx + 100, y, 140, 36)}

    def acal_click(self, pos):
        b = self.acal_buttons()
        if b["save"].collidepoint(pos) and any(r.get("ok") for r in self.acal_result.values()):
            res, self.acal_result = self.acal_result, None
            threading.Thread(target=self.save_and_flash, args=(res,), daemon=True).start()
        elif b["redo"].collidepoint(pos):
            self.acal_result = None
            self.acal_toggle()
        elif b["cancel"].collidepoint(pos):
            self.acal_result = None
            self.log.write("autocal_cancel")

    def save_and_flash(self, res):
        f = self.flash = {"state": "run", "msg": "writing calibration.json"}
        try:
            file_id, warns = autocal.write_calibration(res)
            self.log.write("autocal_saved", file_id=file_id, warnings=warns)
            sketch = os.path.join(ROOT, "firmware", "PodWheel")
            flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
            f["msg"] = "compiling the firmware with it..."
            r = subprocess.run([ACLI, "compile", "-b", FQBN_DEBUG, sketch], capture_output=True, text=True, creationflags=flags)
            if r.returncode:
                raise RuntimeError("compile failed: " + (r.stdout + r.stderr).strip().splitlines()[-1])
            f["msg"] = "flashing the board... wait, don't test yet"
            port = self.serial.port
            f["port_closed"] = True
            time.sleep(0.1)
            self.serial.close()
            r = subprocess.run([ACLI, "upload", "-b", FQBN_DEBUG, "-p", port, sketch], capture_output=True, text=True, creationflags=flags)
            if r.returncode:
                raise RuntimeError("upload failed: " + (r.stdout + r.stderr).strip().splitlines()[-1])
            f["msg"] = "board restarting..."
            for _ in range(20):                                # the port comes back after the reset
                time.sleep(0.5)
                try:
                    self.serial = SerialInput(port)
                    break
                except Exception:
                    continue
            else:
                raise RuntimeError(f"{port} did not come back")
            f["port_closed"] = False
            time.sleep(1.0)
            self.serial.write(b"c\n")
            for _ in range(30):
                time.sleep(0.1)
                if self.serial.caldump and self.serial.caldump[1] == file_id:
                    break
            if not (self.serial.caldump and self.serial.caldump[1] == file_id):
                raise RuntimeError("the board did not confirm the new calibration")
            self.flash = {"state": "ok", "msg": f"new calibration active (file {file_id}): you can test",
                          "until": time.monotonic() + 8}
            self.log.write("autocal_flashed", file_id=file_id)
        except Exception as e:
            self.flash = {"state": "error", "msg": str(e), "until": time.monotonic() + 20}
            self.log.write("autocal_flash_error", error=str(e))

    def draw_probe(self):
        if not self.probe:
            return
        pg, scr = self.pg, self.screen
        box = pg.Rect(350, 70, 340, 420)
        pg.draw.rect(scr, COL["bg"], box, border_radius=6)
        pg.draw.rect(scr, COL["red"], box, 2, border_radius=6)
        v = abs(self.out["yaw"])
        lines = ["FINDING THE GAME'S DEADZONE", "", "In the game: fly straight, some thrust.",
                 "The tool now slowly turns RIGHT on its own", "(your lever gap is ignored).", "",
                 "Press any PodWheel button (or F8)", "the moment the pod starts to turn.", "", "Esc / Stop probe = cancel"]
        for i, s in enumerate(lines):
            self.text(s, (box.left + 18, box.top + 16 + i * 22), "ink" if i in (0, 6, 7) else "muted", self.small)
        self.text(f"yaw sent: {v:.2f}", (box.centerx, box.bottom - 120), "bone", self.big, "midtop")
        bar = pg.Rect(box.left + 18, box.bottom - 60, box.width - 36, 12)
        pg.draw.rect(scr, COL["line"], bar, border_radius=3)
        pg.draw.rect(scr, COL["bone"], (bar.left, bar.top, v / 0.5 * bar.width, bar.height), border_radius=3)
        self.text("0", (bar.left, bar.bottom + 4), "muted", self.small)
        self.text("0.50", (bar.right, bar.bottom + 4), "muted", self.small, "topright")

    def draw_calibration(self):
        pg, scr = self.pg, self.screen
        r = self.acal_button()
        on = self.acal is not None
        if self.serial:
            pg.draw.rect(scr, COL["red"] if on else COL["bone"], r, 0, border_radius=4)
            self.text("Finish calibration" if on else "Calibrate levers", r.center, "ink" if on else "bg", self.small, "center")
        if self.flash:
            st = self.flash["state"]
            if st != "run" and time.monotonic() > self.flash.get("until", 0):
                self.flash = None
            else:
                col = {"run": "bone", "ok": "green", "error": "red"}[st]
                box = pg.Rect(350, 70, 340, 70)
                pg.draw.rect(scr, COL["bg"], box, border_radius=6)
                pg.draw.rect(scr, COL[col], box, 2, border_radius=6)
                self.text({"run": "CALIBRATION: FLASHING", "ok": "CALIBRATION DONE", "error": "CALIBRATION NOT FLASHED"}[st],
                          (box.centerx, box.top + 10), col, self.font, "midtop")
                self.text(self.flash["msg"][:52], (box.centerx, box.top + 38), "ink", self.small, "midtop")
        if on:
            box = pg.Rect(350, 70, 340, 420)
            pg.draw.rect(scr, COL["bg"], box, border_radius=6)
            pg.draw.rect(scr, COL["red"], box, 2, border_radius=6)
            lines = ["CALIBRATING - move both levers:", "", "1. pull back to the brake stop",
                     "2. push all the way to the front stop", "3. rest 1-2 s against the gate wall",
                     "   (from the front stop or from idle)", "4. let go: back on the idle click", "",
                     "then click Finish calibration"]
            for i, s in enumerate(lines):
                self.text(s, (box.left + 18, box.top + 16 + i * 22), "ink" if i == 0 else "muted", self.small)
            n = len(self.acal["ts"])
            if n:
                for k, name, x in ((0, "L", box.left + 18), (1, "R", box.left + 180)):
                    vals = self.acal["L" if k == 0 else "R"]
                    self.text(f"{name} raw {vals[-1]}", (x, box.top + 240), "bone", self.font)
                    self.text(f"min {min(vals)}  max {max(vals)}", (x, box.top + 264), "muted", self.small)
            self.text(f"{time.monotonic() - self.acal['t0']:.0f} s, {n} readings", (box.left + 18, box.bottom - 30), "muted", self.small)
        if self.acal_result:
            ov = pg.Surface((self.W, self.H), pg.SRCALPHA)
            ov.fill((0, 0, 0, 200))
            scr.blit(ov, (0, 0))
            box = pg.Rect(self.W // 2 - 460, self.H // 2 - 250, 920, 460)
            pg.draw.rect(scr, COL["panel"], box, border_radius=8)
            pg.draw.rect(scr, COL["bone"], box, 1, border_radius=8)
            self.text("CALIBRATION FOUND - check it, then Save + flash", (box.left + 24, box.top + 16), "ink", self.font)
            for row, (name, res) in enumerate(self.acal_result.items()):
                y = box.top + 60 + row * 170
                self.text("LEFT LEVER" if name == "lever_L" else "RIGHT LEVER", (box.left + 24, y), "bone", self.font)
                if not res.get("ok"):
                    self.text("not usable: " + "; ".join(res["warn"]), (box.left + 24, y + 30), "red", self.small)
                    continue
                d = res["deg"]
                self.text(f"brake stop {res['lo' if res['fwd_hi'] else 'hi']}   idle {res['mid']}   gate {res['gate'] or '-'}   "
                          f"front stop {res['hi' if res['fwd_hi'] else 'lo']}      (raw)", (box.left + 24, y + 28), "ink", self.small)
                self.text(f"real degrees from idle: brake {d['brake']}   gate {d['gate'] if d['gate'] is not None else '-'}   "
                          f"front {d['front']}", (box.left + 24, y + 48), "muted", self.small)
                # travel bar: brake stop .. front stop, pauses as ticks
                bar = pg.Rect(box.left + 24, y + 80, box.width - 48, 14)
                lo, hi = res["lo"], res["hi"]
                xo = lambda v: bar.left + (v - lo) / max(1, hi - lo) * bar.width
                if not res["fwd_hi"]:
                    xo = lambda v, f=xo: bar.left + bar.right - f(v)
                pg.draw.rect(scr, COL["line"], bar, border_radius=3)
                bs = lo if res["fwd_hi"] else hi                  # brake stop: drawn at the left end
                pg.draw.rect(scr, COL["red"], (min(xo(bs), xo(res["mid"])), bar.top, abs(xo(res["mid"]) - xo(bs)), bar.height))
                for v, dur in res["pauses"]:
                    pg.draw.line(scr, COL["muted"], (xo(v), bar.top - 6), (xo(v), bar.bottom + 6), 1)
                for v, lab, col in ((res["mid"], "idle", "ink"), (res["gate"], "gate", "blue")):
                    if v:
                        pg.draw.line(scr, COL[col], (xo(v), bar.top - 10), (xo(v), bar.bottom + 10), 3)
                        self.text(lab, (xo(v), bar.bottom + 12), col, self.small, "midtop")
                self.text("brake", (bar.left, bar.bottom + 12), "red", self.small)
                self.text("front stop", (bar.right, bar.bottom + 12), "muted", self.small, "topright")
                for i, w in enumerate(res["warn"]):
                    self.text("! " + w, (box.left + 24, y + 128 + i * 18), "red", self.small)
            for key, r in self.acal_buttons().items():
                usable = key != "save" or any(x.get("ok") for x in self.acal_result.values())
                pg.draw.rect(scr, COL["bone"] if key == "save" and usable else COL["line"], r, 0 if key == "save" else 1, border_radius=4)
                self.text({"save": "Save + flash", "redo": "Redo", "cancel": "Cancel"}[key], r.center,
                          "bg" if key == "save" and usable else "muted", self.small, "center")

    # ---------------------------------------------------------- recorder --
    def rec_button(self):
        return self.pg.Rect(self.TX + 20, 578, 270, 36)

    def rec_toggle(self):
        if self.comment is not None:
            return
        if self.rec is None:
            self.rec, self.rec_started = [], time.monotonic()
            if self.serial:
                self.serial.take_lines()
            self.log.write("rec_start", tune=tune_values(self.cfg))
        else:
            self.comment = ""                             # ask for a comment, then save
            self.pg.key.start_text_input()

    def rec_save(self):
        d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recordings")
        os.makedirs(d, exist_ok=True)
        path = os.path.join(d, time.strftime("%Y-%m-%d_%H%M%S") + ".jsonl")
        with open(path, "w", encoding="utf-8") as f:
            f.write(json.dumps({"kind": "recording", "comment": self.comment, "samples": len(self.rec),
                                "seconds": round(time.monotonic() - self.rec_started, 1),
                                "tune": tune_values(self.cfg), "input": self.serial.name if self.serial else self.inp.name},
                               ensure_ascii=False) + "\n")
            for s in self.rec:
                f.write(json.dumps(s) + "\n")
        self.log.write("rec_saved", path=path, comment=self.comment, samples=len(self.rec))
        self.tune_msg = f"recording saved ({len(self.rec)} samples)"
        print(f"recording: {path}")
        self.rec, self.comment = None, None
        self.pg.key.stop_text_input()

    def draw_recorder(self):
        pg, scr = self.pg, self.screen
        r = self.rec_button()
        on = self.rec is not None
        pg.draw.rect(scr, COL["red"] if on else COL["line"], r, 0 if on else 1, border_radius=4)
        lab = (f"Stop recording  {time.monotonic() - self.rec_started:4.1f} s  ({len(self.rec)})" if on
               else "Record raw data")
        self.text(lab, r.center, "ink" if on else "muted", self.small, "center")
        if self.comment is not None:
            ov = pg.Surface((self.W, self.H), pg.SRCALPHA)
            ov.fill((0, 0, 0, 190))
            scr.blit(ov, (0, 0))
            box = pg.Rect(self.W // 2 - 380, self.H // 2 - 80, 760, 160)
            pg.draw.rect(scr, COL["panel"], box, border_radius=8)
            pg.draw.rect(scr, COL["bone"], box, 1, border_radius=8)
            self.text("What were you doing / what felt wrong? (for the analysis)", (box.left + 20, box.top + 18), "ink")
            field = pg.Rect(box.left + 20, box.top + 52, box.width - 40, 36)
            pg.draw.rect(scr, COL["bg"], field, border_radius=4)
            cursor = "_" if int(time.monotonic() * 2) % 2 else " "
            self.text(self.comment[-80:] + cursor, (field.left + 8, field.top + 9), "bone")
            self.text("Enter = save    Esc = save without comment", (box.left + 20, box.bottom - 34), "muted", self.small)

    def comment_key(self, ev):
        pg = self.pg
        if ev.type == pg.TEXTINPUT:
            self.comment += ev.text
        elif ev.type == pg.KEYDOWN:
            if ev.key in (pg.K_RETURN, pg.K_KP_ENTER):
                self.rec_save()
            elif ev.key == pg.K_ESCAPE:
                self.comment = ""
                self.rec_save()
            elif ev.key == pg.K_BACKSPACE:
                self.comment = self.comment[:-1]

    def draw_tuning(self):
        pg, scr, x0 = self.pg, self.screen, self.TX
        pg.draw.rect(scr, COL["panel"], (x0, 70, self.TW - 10, 470), border_radius=6)
        self.text("STEERING (yaw) - LIVE", (x0 + (self.TW - 10) // 2, 82), "muted", self.small, "midtop")
        for i, (name, label, lo, hi, fmt) in enumerate(TUNE):
            r = self.tune_track(i)
            v = self.cfg[name]
            changed = abs(v - self.saved_cfg[name]) > 1e-6
            self.text(label, (r.left, r.top - 22), "muted", self.small)
            self.text(fmt.format(v), (r.right, r.top - 24), "bone" if changed else "ink", self.font, "topright")
            pg.draw.rect(scr, COL["line"], r, border_radius=4)
            kx = r.left + (v - lo) / (hi - lo) * r.width
            pg.draw.rect(scr, COL["bone"], (r.left, r.top, max(0, kx - r.left), r.height), border_radius=4)
            pg.draw.circle(scr, COL["ink"], (int(kx), r.centery), 8)
        # curve: yaw out against the gap between the levers, 0 .. the gate
        box = pg.Rect(x0 + 20, 380, self.TW - 50, 72)
        pg.draw.rect(scr, COL["line"], box, 1, border_radius=3)
        g = self.cfg["lever_gate"]
        probe = Mixer(self.cfg)
        pts = [(box.left + k / 60 * box.width, box.bottom - probe.mix(g * k / 60, 0, 0, 0)["yaw"] * box.height)
               for k in range(61)]
        pg.draw.lines(scr, COL["bone"], False, pts, 2)
        diff = abs(self.state["lever_l"] - self.state["lever_r"])
        cx = box.left + clamp(diff / g, 0, 1) * box.width
        cy = box.bottom - clamp(abs(self.out["yaw"]), 0, 1) * box.height
        pg.draw.circle(scr, COL["red"], (int(cx), int(cy)), 6)
        self.text(f"lever gap {diff:4.1f} deg -> yaw {abs(self.out['yaw']) * 100:3.0f}%", (box.left, box.top - 20), "ink", self.small)
        self.text("0", (box.left, box.bottom + 3), "muted", self.small)
        self.text(f"{g:.0f} deg (gate)", (box.right, box.bottom + 3), "muted", self.small, "topright")
        for key, r in self.tune_buttons().items():
            if key == "probe":
                pg.draw.rect(scr, COL["red"] if self.probe else COL["line"], r, 0 if self.probe else 1, border_radius=4)
                self.text("Stop probe" if self.probe else "Find the game's deadzone", r.center,
                          "ink" if self.probe else "muted", self.small, "center")
                continue
            pg.draw.rect(scr, COL["bone"] if key == "save" else COL["line"], r, 0 if key == "save" else 1, border_radius=4)
            self.text("Save to config.h" if key == "save" else "Reset", r.center, "bg" if key == "save" else "muted", self.small, "center")
        full = g / self.cfg["YAW_GAIN"] if self.cfg["YAW_GAIN"] else 0
        self.text(f"full lock: levers {full:.0f} deg apart", (x0 + 20, 508), "muted", self.small)
        if self.tune_msg:
            self.text(self.tune_msg, (x0 + 20, 563), "green" if not self.tune_msg.startswith("save failed") else "red", self.small)

    def draw(self):
        pg, scr = self.pg, self.screen
        scr.fill(COL["bg"])
        r = self.text("PODWHEEL", (24, 18), "ink", self.big)
        self.text("virtual controller", (r.right + 12, r.bottom - 18), "muted", self.small)
        ok = self.vpad is not None
        status = "virtual Xbox 360 pad: CONNECTED" if ok else f"virtual pad OFF  ({self.vpad_err or '--no-pad'})"
        self.text(status, (self.W - 24, 22), "green" if ok else "red", self.small, "topright")
        self.text(f"input: {self.serial.name if self.serial else self.inp.name}", (self.W - 24, 42), "muted", self.small, "topright")
        if self.hid.msg:
            self.text(self.hid.msg, (24, 56), "green" if self.hid.active else "red", self.small)

        self.draw_tuning()
        self.draw_lever("lever_l", "LEFT ENGINE")
        self.draw_lever("lever_r", "RIGHT ENGINE")

        pg.draw.rect(scr, COL["panel"], (350, 70, 340, 420), border_radius=6)
        self.text("WHAT THE GAME RECEIVES", (520, 82), "muted", self.small, "midtop")
        self.bar("R2  thrust", self.out["thrust"], 112)
        self.bar("L2  brake", self.out["brake"], 160)
        self.bar("LX  yaw", self.out["yaw"], 208, centered=True)
        self.bar("LY  pitch", self.out["pitch"], 256, centered=True)
        # stick dot
        box = pg.Rect(460, 312, 120, 120)
        pg.draw.rect(scr, COL["line"], box, 1, border_radius=4)
        pg.draw.line(scr, COL["line"], box.midtop, box.midbottom)
        pg.draw.line(scr, COL["line"], box.midleft, box.midright)
        dot = (box.centerx + self.out["yaw"] * 58, box.centery - self.out["pitch"] * 58)
        pg.draw.circle(scr, COL["bone"], (int(dot[0]), int(dot[1])), 7)
        self.text("left stick", (box.centerx, box.bottom + 6), "muted", self.small, "midtop")
        if self.vpad:
            with self.vpad.lock:
                large, small = self.vpad.rumble
            if large or small:
                self.text(f"rumble {large:3d}/{small:3d}", (520, 466), "blue", self.small, "midtop")

        # buttons
        names = [("boost", "X boost"), ("drift", "[] drift"), ("ability", "L1 ability"),
                 ("arm", "R3 BLUEJET"), ("up", "up"), ("down", "dn"), ("left", "lt"), ("right", "rt"),
                 ("start", "options"), ("circle", "O"), ("view", "create")]
        x = 24
        for key, lab in names:
            on = self.buttons.get(key)
            r = self.text(lab, (x + 10, 512), "bg" if on else "muted", self.small)
            box = r.inflate(18, 10)
            pg.draw.rect(scr, COL["red" if key == "arm" else "bone"] if on else COL["line"], box,
                         0 if on else 1, border_radius=4)
            self.text(lab, (x + 10, 512), "bg" if on else "muted", self.small)
            x = box.right + 8

        # help
        y, x = 550, 24
        for i, (k, d) in enumerate(KEYS_HELP):
            col_x = x + (i % 4) * 250
            row_y = y + (i // 4) * 20
            r = self.text(k, (col_x, row_y), "bone", self.small)
            self.text(d, (r.right + 8, row_y), "muted", self.small)
        r = self.ontop_button()
        pg.draw.rect(scr, COL["bone"] if self.on_top else COL["line"], r, 0 if self.on_top else 1, border_radius=4)
        self.text("Always on top: ON" if self.on_top else "Always on top: OFF", r.center,
                  "bg" if self.on_top else "muted", self.small, "center")
        r = self.vpad_button()
        pg.draw.rect(scr, COL["line"] if self.vpad else COL["green"], r, 1 if self.vpad else 0, border_radius=4)
        self.text("Disconnect pad" if self.vpad else "Connect pad", r.center, "muted" if self.vpad else "bg", self.small, "center")
        self.draw_recorder()
        self.draw_probe()
        self.draw_calibration()
        pg.display.flip()

    # ---------------------------------------------------------- loop ---
    def run(self):
        pg = self.pg
        clock = pg.time.Clock()
        running = True
        while running:
            dt = clock.tick(250) / 1000.0
            for ev in pg.event.get():
                if ev.type == pg.QUIT:
                    if self.rec is not None:              # don't lose a take on close
                        self.comment = self.comment or "(window closed while recording)"
                        self.rec_save()
                    running = False
                elif self.comment is not None:
                    self.comment_key(ev)                  # typing the comment: nothing else reacts
                elif self.acal_result is not None:
                    if ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1:
                        self.acal_click(ev.pos)           # the calibration result is modal
                elif ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1 and self.ontop_button().collidepoint(ev.pos):
                    self.set_on_top(not self.on_top)
                elif ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1 and self.vpad_button().collidepoint(ev.pos):
                    self.vpad_toggle()
                elif ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1 and self.acal_button().collidepoint(ev.pos):
                    self.acal_toggle()
                elif self.probe and ev.type == pg.KEYDOWN and ev.key == pg.K_SPACE:
                    self.probe_stop(abs(self.out["yaw"]))
                elif self.probe and ev.type == pg.KEYDOWN and ev.key == pg.K_ESCAPE:
                    self.probe_stop(None)
                elif ev.type == pg.KEYDOWN and ev.key == pg.K_ESCAPE:
                    running = False
                elif ev.type == pg.KEYDOWN and ev.key == pg.K_m:
                    self.marks += 1
                    self.log.write("mark", n=self.marks, tune=tune_values(self.cfg))
                    self.tune_msg = f"mark {self.marks} logged"
                elif ev.type == pg.KEYDOWN and ev.key == pg.K_j:
                    self.inp.scan(step=1)
                elif ev.type in (pg.CONTROLLERDEVICEADDED, pg.CONTROLLERDEVICEREMOVED):
                    if self.inp.dev is None or ev.type == pg.CONTROLLERDEVICEREMOVED:
                        self.inp.scan()
                elif ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1 and self.rec_button().collidepoint(ev.pos):
                    self.rec_toggle()
                elif ev.type == pg.MOUSEBUTTONDOWN and ev.button == 1:
                    self.tune_drag = self.tune_hit(ev.pos)
                    if self.tune_drag is not None:
                        self.tune_set(self.tune_drag, ev.pos[0])
                    elif not self.tune_click(ev.pos):
                        self.drag = self.mouse_lever(ev.pos)
                elif ev.type == pg.MOUSEBUTTONUP and ev.button == 1:
                    if self.tune_drag is not None:
                        name = TUNE[self.tune_drag][0]
                        self.log.write("tune", changed=name, value=self.cfg[name], tune=tune_values(self.cfg))
                    self.drag = self.tune_drag = None
                elif ev.type == pg.MOUSEMOTION and self.tune_drag is not None:
                    self.tune_set(self.tune_drag, ev.pos[0])
                elif ev.type == pg.MOUSEMOTION and self.drag:
                    self.mouse_lever(ev.pos)
            self.update(dt)
            self.draw()
        if self.vpad:
            self.vpad.neutral()
        if self.serial:
            self.serial.close()
        self.hid.restore()
        self.log.write("session_end", tune=tune_values(self.cfg))
        self.log.close()
        pg.quit()


def main():
    ap = argparse.ArgumentParser(description="PodWheel virtual controller")
    ap.add_argument("--selftest", action="store_true", help="check the mixing maths and exit")
    ap.add_argument("--no-pad", action="store_true", help="don't create the virtual Xbox pad (preview only)")
    ap.add_argument("--no-hidhide", action="store_true", help="don't hide the DualSense from games")
    ap.add_argument("--unhide", action="store_true", help="give the DualSense back to games (after a crash) and exit")
    ap.add_argument("--allow-xbox", action="store_true", help="also accept real Xbox controllers as input")
    ap.add_argument("--serial", metavar="PORT", help="drive the virtual Xbox pad from PodWheel debug serial, e.g. COM7")
    args = ap.parse_args()
    if args.selftest:
        sys.exit(selftest())
    if args.unhide:
        HidHide().restore()
        print("DualSense visible to games again.")
        return
    App(args).run()


if __name__ == "__main__":
    main()
