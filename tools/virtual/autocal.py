"""Free-move lever calibration: find brake stop, idle, gate wall and front stop in a recording.

You move each lever through its whole travel, rest it a second on the afterburner gate wall
and let it go back to idle; this finds the four positions in the raw pot readings:
  * the two hard stops = the ends of the travel (0.5 / 99.5 percentiles, so a glitch is ignored)
  * idle = where the lever sat still at the end (hands off), else where it sat still longest
  * forward = the longer side of idle (the brake zone is the short one, like the firmware)
  * gate = the longest still spot between idle and the front stop, clear of both
"""
import os
import sys
import time

COUNTS_PER_DEG = 4092 / 235.0       # POT_DEG in config.h
STILL_COUNTS = 8                    # a pause: the reading stays within this many counts...
STILL_S = 0.25                      # ...for at least this long
MERGE_COUNTS = 20                   # pauses this close are the same spot
GATE_MIN_S = 0.4                    # a gate pause must last this long in total
END_MARGIN = 0.06                   # the gate is at least 6 % of the forward travel from idle and the stop


def pauses(ts, vals):
    """Still stretches: [(median value, duration s, end time)]."""
    out, i, n = [], 0, len(vals)
    while i < n:
        lo = hi = vals[i]
        j = i
        while j + 1 < n:
            v = vals[j + 1]
            if max(hi, v) - min(lo, v) > STILL_COUNTS:
                break
            lo, hi = min(lo, v), max(hi, v)
            j += 1
        if ts[j] - ts[i] >= STILL_S:
            seg = sorted(vals[i:j + 1])
            out.append((seg[len(seg) // 2], ts[j] - ts[i], ts[j]))
        i = j + 1
    return out


def clusters(ps):
    """Merge pauses at the same spot: [(value, total duration, last end time)]."""
    out = []
    for v, d, e in sorted(ps):
        if out and abs(v - out[-1][0]) <= MERGE_COUNTS:
            v0, d0, e0 = out[-1]
            out[-1] = ((v0 * d0 + v * d) / (d0 + d), d0 + d, max(e0, e))
        else:
            out.append((v, d, e))
    return out


def analyze(ts, vals):
    """One lever: {lo, mid, hi, gate, warn, ...} in raw counts (gate 0 = not found)."""
    warn = []
    if len(vals) < 50:
        return {"ok": False, "warn": ["not enough data: move the lever for a few seconds"]}
    s = sorted(vals)
    lo, hi = s[int(len(s) * 0.005)], s[int(len(s) * 0.995) - 1]
    ps = pauses(ts, vals)
    cl = clusters(ps)
    # idle is never on a hard stop
    inner = lambda v: lo + 0.05 * (hi - lo) < v < hi - 0.05 * (hi - lo)
    if not any(inner(c[0]) for c in cl):
        return {"ok": False, "lo": lo, "hi": hi, "warn": ["the lever never sat still on idle: let it go at the end"]}
    last = max(ps, key=lambda p: p[2])
    if ts[-1] - last[2] < 1.0 and inner(last[0]):
        idle = min(cl, key=lambda c: abs(c[0] - last[0]))[0]
    else:
        idle = max((c for c in cl if inner(c[0])), key=lambda c: c[1])[0]
        warn.append("it wasn't resting on idle at the end: idle taken where it sat still longest")
    fwd_hi = hi - idle >= idle - lo
    stop = hi if fwd_hi else lo
    travel = abs(stop - idle)
    back = abs((lo if fwd_hi else hi) - idle)
    if travel < 15 * COUNTS_PER_DEG:
        warn.append(f"forward travel only {travel / COUNTS_PER_DEG:.0f} deg: did it reach the front stop?")
    if back < 3 * COUNTS_PER_DEG:
        warn.append(f"brake travel only {back / COUNTS_PER_DEG:.1f} deg: did it reach the brake stop?")
    margin = END_MARGIN * travel
    cand = [c for c in cl if c[1] >= GATE_MIN_S and margin < (c[0] - idle) * (1 if fwd_hi else -1) < travel - margin]
    gate = round(max(cand, key=lambda c: c[1])[0]) if cand else 0
    if not gate:
        warn.append("no gate found: rest the lever on the gate wall for a second")
    return {"ok": True, "lo": int(lo), "mid": int(round(idle)), "hi": int(hi), "gate": int(gate), "fwd_hi": fwd_hi,
            "deg": {"brake": round(back / COUNTS_PER_DEG, 1), "front": round(travel / COUNTS_PER_DEG, 1),
                    "gate": round(abs(gate - idle) / COUNTS_PER_DEG, 1) if gate else None},
            "pauses": [(round(v), round(d, 2)) for v, d, _ in cl], "warn": warn}


def write_calibration(results):
    """results: {"lever_L": analyze(...), "lever_R": ...} -> writes calibration.json + calibration.h, returns file id."""
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    import json
    import cal_header
    cal = json.load(open(cal_header.JSON, encoding="utf-8"))
    stamp = time.strftime("%Y-%m-%d %H:%M") + " virtual autocal"
    for name, r in results.items():
        if r.get("ok"):
            cal["axes"][name] = {"zero": 0, "lo": r["lo"], "mid": r["mid"], "hi": r["hi"], "gate": r["gate"], "measured": stamp}
    rows = [f'    "{k}": {json.dumps(v, ensure_ascii=False)}' for k, v in cal["axes"].items()]
    with open(cal_header.JSON, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n  "_about": ' + json.dumps(cal.get("_about", ""), ensure_ascii=False) + ',\n  "axes": {\n'
                + ",\n".join(rows) + "\n  }\n}\n")
    text, file_id = cal_header.header(cal)
    with open(cal_header.HEADER, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return file_id, cal_header.check(cal["axes"])
