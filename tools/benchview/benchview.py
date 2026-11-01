#!/usr/bin/env python3
"""PodWheel bench view: live levers, twist grips and buttons from the debug firmware.

The debug build (firmware compiled for arduino:avr:leonardo, not XInput) prints one line
every 50 ms on the serial port at 115200 baud (sendPad() in PodWheel.ino). This reads it,
streams it to index.html over server-sent events and shows the page in a pywebview window.

    python tools/benchview/benchview.py              find the board (Arduino VID, else first non-Bluetooth port)
    python tools/benchview/benchview.py --port=COM7
    python tools/benchview/benchview.py --demo       fake data, no board needed
    python tools/benchview/benchview.py --browser    open in the default browser instead of a window

The page shows both sides at once; Auto test, Calibrate and Console test run on the left side, the
right side or both together. "Buzz L / R" runs a grip motor through the debug build's 'h' command.
"Release port" in the page frees the port (to flash with arduino-cli) until "Connect".
"Calibrate" runs a guided calibration and writes firmware/calibration.json; "Save + flash" also runs
tools/cal_header.py and flashes the debug build (arduino-cli: --acli, $ARDUINO_CLI or on PATH), then
asks the board for its calibration ('c' -> a [CALDUMP] line) to check it took the file.
Everything is logged to tools/benchview/logs/<date_time>.jsonl, one JSON object per line: every serial
line as received ("line", with its parsed sample when it is one), status changes, and what was done in
the page ("ui": idle set, marks with a label, min/max reset). "New session" starts a new file.
"""
import argparse
import json
import math
import os
import queue
import random
import re
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import serial
import serial.tools.list_ports

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import cal_header  # noqa: E402
FQBN = "arduino:avr:micro"          # the debug build (serial + HID); the XInput build has no serial port
ACLI_DEFAULT = os.environ.get("ARDUINO_CLI", "arduino-cli")   # arduino-cli on the PATH, or set ARDUINO_CLI
BAUD = 115200
SAMPLE_S = 0.045                    # samples kept (shown + logged): ~20 Hz of the board's 100 Hz
ARDUINO_VIDS = {0x2341, 0x2A03, 0x1B4F}     # Arduino, Arduino.org, SparkFun (Pro Micro)
BUTTONS = ["BOOST", "DRIFT", "ABILITY", "TRIGGER_R", "AUX", "UP", "DOWN", "LEFT", "RIGHT",
           "ARM", "START", "CIRCLE", "VIEW"]   # BT_* order in firmware/PodWheel/types.h

LINE = re.compile(r"raw L/R/tL/tR/ped ([-\d ]+)\| deg (\S+) (\S+) \| thrust (\S+) brake (\S+) yaw (\S+) pitch (\S+)"
                  r"( AFTERBURNER)? \| btn ([01]+) out 0x([0-9A-Fa-f]+)")


CALDUMP = re.compile(r"\[CALDUMP\] file (\d+) board (\d+) valid (\d)((?: \| -?\d+ -?\d+ -?\d+ -?\d+ -?\d+)+)")


LED = re.compile(r"\[LED\] brightness (\d+)")


def parse_caldump(line):
    m = CALDUMP.search(line)
    if not m:
        return None
    axes = [[int(v) for v in part.split()] for part in m.group(4).split("|")[1:]]
    return {"kind": "caldump", "file": int(m.group(1)), "board": int(m.group(2)), "valid": m.group(3) == "1", "axes": axes}


def parse(line):
    m = LINE.search(line)
    if not m:
        return None
    return {"t": time.time(), "cal": line.startswith("[CAL]"), "fault": "[SENSOR FAULT]" in line,
            "raw": [int(v) for v in m.group(1).split()], "deg": [float(m.group(2)), float(m.group(3))],
            "thrust": float(m.group(4)), "brake": float(m.group(5)), "yaw": float(m.group(6)),
            "pitch": float(m.group(7)), "ab": bool(m.group(8)), "btn": m.group(9), "out": m.group(10)}


class Log:
    """Appends every message to a .jsonl file, with a timestamp."""
    def __init__(self):
        os.makedirs(os.path.join(HERE, "logs"), exist_ok=True)
        self.lock, self.f = threading.Lock(), None
        self.restart()

    def restart(self):
        """Closes the current file and starts a new one (the page's "New session")."""
        with self.lock:
            if self.f:
                self.f.close()
            self.path = os.path.join(HERE, "logs", time.strftime("%Y-%m-%d_%H%M%S") + ".jsonl")
            self.f = open(self.path, "a", encoding="utf-8", buffering=1)
        return self.path

    def write(self, msg):
        with self.lock:
            self.f.write(json.dumps({"ts": round(time.time(), 3), **msg}) + "\n")


class Hub:
    """Fans every message out to the open event streams, and logs it."""
    def __init__(self, log):
        self.subs, self.lock, self.status = [], threading.Lock(), {"kind": "status", "state": "starting"}
        self.log = log

    def subscribe(self):
        q = queue.Queue(maxsize=200)
        with self.lock:
            self.subs.append(q)
        q.put(self.status)
        return q

    def unsubscribe(self, q):
        with self.lock:
            self.subs.remove(q)

    def publish(self, msg, line=None):
        if msg.get("kind") == "status":
            if msg == self.status:
                return
            self.status = msg
        self.log.write({**msg, "line": line} if line is not None else msg)
        with self.lock:
            for q in self.subs:
                try:
                    q.put_nowait(msg)
                except queue.Full:
                    pass


def find_port():
    ports = list(serial.tools.list_ports.comports())
    for p in ports:
        if p.vid in ARDUINO_VIDS:
            return p.device
    for p in ports:
        if "bluetooth" not in (p.description or "").lower():
            return p.device
    return None


def serial_loop(hub, port_arg, hold, tx):
    while True:
        if hold.is_set():
            hub.publish({"kind": "status", "state": "released"})
            while hold.is_set():
                time.sleep(0.2)
        port = port_arg or find_port()
        if not port:
            hub.publish({"kind": "status", "state": "waiting", "detail": "no board found: plug in the USB cable"})
            time.sleep(1)
            continue
        try:
            with serial.Serial(port, BAUD, timeout=0.5) as ser:
                hub.publish({"kind": "status", "state": "connected", "port": port})
                tx.put(b"c\n")                                   # what calibration is the board using?
                buf, last_sample = b"", 0.0
                while not hold.is_set():
                    while not tx.empty():
                        ser.write(tx.get())
                    buf += ser.read(ser.in_waiting or 1)
                    while b"\n" in buf:
                        raw, buf = buf.split(b"\n", 1)
                        line = raw.decode("ascii", "replace").strip()
                        if not line:
                            continue
                        sample = parse(line)
                        led = None if sample else LED.search(line)
                        dump = None if sample else parse_caldump(line) or (led and {"kind": "led", "pct": int(led.group(1))})
                        msg = {"kind": "sample", **sample} if sample else dump or {"kind": "log", "text": line}
                        if sample:                               # the board prints 100 Hz: show and log 20 Hz
                            now = time.monotonic()
                            if now - last_sample < SAMPLE_S:
                                continue
                            last_sample = now
                        hub.publish(msg, line)
        except (serial.SerialException, OSError) as e:
            hub.publish({"kind": "status", "state": "waiting", "port": port, "detail": str(e).split(":")[0]})
            time.sleep(1)


def demo_loop(hub):
    """A lever swept idle -> gate -> brake and a twist grip rocking, to try the page without a board."""
    hub.publish({"kind": "status", "state": "connected", "port": "demo"})
    t0 = time.time()
    while True:
        t = time.time() - t0
        lever = 30 * math.sin(t * 0.7) + 18 * max(0, math.sin(t * 0.23))      # deg, + = forward
        lever_l = 30 * math.sin(t * 0.7 + 0.6) + 18 * max(0, math.sin(t * 0.23))
        twist = 22 * math.sin(t * 1.3)
        twist_l = 18 * math.sin(t * 0.9)
        noise = lambda: random.randint(-2, 2)
        raw = lambda deg, s=1: int(2048 + s * deg * 4095 / 270 + noise())
        thrust = min(1, max(0, max(lever, lever_l) / 40))
        brake = min(1, max(0, -min(lever, lever_l) / 15))
        btn = ["0"] * len(BUTTONS)
        btn[0] = "1" if int(t) % 5 == 0 else "0"
        btn[1] = "1" if int(t) % 6 == 2 else "0"
        btn[3] = "1" if int(t * 2) % 7 == 3 else "0"
        hub.publish({"kind": "sample", "t": time.time(), "cal": False, "fault": False,
                     "raw": [raw(lever_l), raw(lever), raw(twist_l), raw(twist, -1), 0],
                     "deg": [round(lever_l, 1), round(lever, 1)],
                     "thrust": round(thrust, 2), "brake": round(brake, 2), "yaw": round(max(-1, min(1, (lever_l - lever) / 25)), 2),
                     "pitch": round(twist / 30, 2), "ab": max(lever, lever_l) > 42.5, "btn": "".join(btn), "out": "0"})
        time.sleep(0.05)


def flash(hub, hold, tx, acli):
    """Compile and upload the debug build with the current calibration.h, then ask for a CALDUMP."""
    def run(stage, args):
        hub.publish({"kind": "flash", "stage": stage, "state": "running"})
        r = subprocess.run([acli, *args], capture_output=True, text=True)
        out = (r.stdout + r.stderr).strip().splitlines()
        hub.publish({"kind": "flash", "stage": stage, "state": "ok" if r.returncode == 0 else "error", "out": out[-6:]})
        return r.returncode == 0
    sketch = os.path.join(ROOT, "firmware", "PodWheel")
    if not run("compile", ["compile", "-b", FQBN, sketch]):
        return
    port = hub.status.get("port") or find_port()
    hold.set()
    time.sleep(1.0)                                            # let serial_loop close the port
    try:
        run("upload", ["upload", "-b", FQBN, "-p", port, sketch])
    finally:
        hold.clear()
    time.sleep(2.5)
    tx.put(b"c\n")


def make_handler(hub, hold, tx, acli):
    class H(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def _send(self, code, body, ctype):
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path in ("/", "/index.html"):
                with open(os.path.join(HERE, "index.html"), "rb") as f:
                    self._send(200, f.read(), "text/html; charset=utf-8")
            elif self.path == "/cal":
                with open(cal_header.JSON, encoding="utf-8") as f:
                    self._send(200, f.read().encode(), "application/json")
            elif self.path == "/flash":
                threading.Thread(target=flash, args=(hub, hold, tx, acli), daemon=True).start()
                self._send(200, b"ok", "text/plain")
            elif self.path.startswith("/led?pct="):
                pct = max(0, min(100, int(self.path.split("=", 1)[1])))
                tx.put(f"b{pct}\n".encode())
                hub.publish({"kind": "ui", "action": "led", "pct": pct})
                self._send(200, b"ok", "text/plain")
            elif self.path.startswith("/haptic?"):
                from urllib.parse import parse_qs
                q = parse_qs(self.path.split("?", 1)[1])
                l, r = (max(0, min(255, int(q.get(k, ["0"])[0]))) for k in ("l", "r"))
                tx.put(f"h{l} {r}\n".encode())
                hub.publish({"kind": "ui", "action": "haptic", "l": l, "r": r})
                self._send(200, b"ok", "text/plain")
            elif self.path == "/caldump":
                tx.put(b"c\n")
                self._send(200, b"ok", "text/plain")
            elif self.path == "/meta":
                self._send(200, json.dumps({"buttons": BUTTONS, "log": hub.log.path}).encode(), "application/json")
            elif self.path == "/restart":
                path = hub.log.restart()
                hub.log.write({"kind": "ui", "action": "session_start"})
                hub.log.write(hub.status)
                print(f"log: {path}")
                self._send(200, json.dumps({"log": path}).encode(), "application/json")
            elif self.path.startswith("/ui?"):
                from urllib.parse import parse_qs
                q = {k: v[0] for k, v in parse_qs(self.path.split("?", 1)[1]).items()}
                hub.publish({"kind": "ui", **q})
                self._send(200, b"ok", "text/plain")
            elif self.path.startswith("/hold"):
                hub.publish({"kind": "ui", "action": "release" if "on=1" in self.path else "connect"})
                (hold.set if "on=1" in self.path else hold.clear)()
                self._send(200, b"ok", "text/plain")
            elif self.path == "/events":
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream")
                self.send_header("Cache-Control", "no-store")
                self.end_headers()
                q = hub.subscribe()
                try:
                    while True:
                        try:
                            msg = q.get(timeout=2)
                            self.wfile.write(f"data: {json.dumps(msg)}\n\n".encode())
                        except queue.Empty:
                            self.wfile.write(b": ping\n\n")
                        self.wfile.flush()
                except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                    pass
                finally:
                    hub.unsubscribe(q)
            else:
                self._send(404, b"not found", "text/plain")

        def do_POST(self):
            if self.path != "/cal":
                return self._send(404, b"not found", "text/plain")
            cal = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            with open(cal_header.JSON, "w", encoding="utf-8", newline="\n") as f:
                f.write(format_cal(cal))
            text, file_id = cal_header.header(cal)
            with open(cal_header.HEADER, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            warnings = cal_header.check(cal["axes"])
            hub.publish({"kind": "ui", "action": "cal_saved", "file_id": file_id, "warnings": warnings,
                         "axes": json.dumps(cal["axes"])})
            self._send(200, json.dumps({"file_id": file_id, "warnings": warnings}).encode(), "application/json")
    return H


def format_cal(cal):
    """The calibration file, one axis per line so a diff shows what changed."""
    rows = [f'    "{k}": {json.dumps(v, ensure_ascii=False)}' for k, v in cal["axes"].items()]
    return ('{\n  "_about": ' + json.dumps(cal.get("_about", ""), ensure_ascii=False) + ',\n  "axes": {\n'
            + ",\n".join(rows) + "\n  }\n}\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port")
    ap.add_argument("--demo", action="store_true")
    ap.add_argument("--browser", action="store_true")
    ap.add_argument("--http", type=int, default=8765)
    ap.add_argument("--acli", default=os.environ.get("ARDUINO_CLI") or (ACLI_DEFAULT if os.path.exists(ACLI_DEFAULT) else "arduino-cli"))
    a = ap.parse_args()

    log = Log()
    hub, hold, tx = Hub(log), threading.Event(), queue.Queue()
    print(f"log: {log.path}")
    target = (lambda: demo_loop(hub)) if a.demo else (lambda: serial_loop(hub, a.port, hold, tx))
    threading.Thread(target=target, daemon=True).start()
    srv = ThreadingHTTPServer(("127.0.0.1", a.http), make_handler(hub, hold, tx, a.acli))
    srv.daemon_threads = True
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{a.http}/"
    print(f"bench view on {url}")

    if not a.browser:
        try:
            import webview
            webview.create_window("PodWheel bench", url, width=1280, height=860, min_size=(900, 640))
            webview.start()
            return
        except Exception as e:   # no pywebview / no WebView2: fall back to the browser
            print(f"pywebview unavailable ({e}), opening the browser")
    import webbrowser
    webbrowser.open(url)
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
