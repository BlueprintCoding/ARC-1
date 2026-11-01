#!/usr/bin/env bash
# Run every interference case in cad/check_clash.scad. A case passes when the
# intersection is empty, or is only faces touching (mean thickness < 0.02 mm:
# parts screwed face to face). Needs OpenSCAD (or set OPENSCAD=/path/to/openscad)
# and Python 3 with numpy (set PYTHON=python if python3 lacks it).
# ONLY=<regex> runs just the matching cases (e.g. ONLY=shell_). CGAL is slow: a few minutes per case.
set -uo pipefail
cd "$(dirname "$0")/.."
OPENSCAD="${OPENSCAD:-openscad}"
JOBS="${JOBS:-4}"
TMP=$(mktemp -d)
run() {  # name -D...
  local name=$1; shift
  [[ "$name" =~ ${ONLY:-.} ]] || return 0
  local log; log=$("$OPENSCAD" -o "$TMP/$name.stl" "$@" cad/check_clash.scad 2>&1)
  if grep -qi "CGAL error\|ERROR:" <<<"$log"; then echo "ERROR $name: $(grep -im1 'error' <<<"$log")"; return; fi
  if grep -q "top level object is empty" <<<"$log"; then echo "PASS $name (empty)"; return; fi
  if [ ! -s "$TMP/$name.stl" ]; then echo "ERROR $name: $(grep -iE 'error' <<<"$log" | head -1)"; return; fi
  "${PYTHON:-python3}" - "$TMP/$name.stl" "$name" <<'PY'
import sys, os
sys.path.insert(0, "tools")
import numpy as np
from check_stl import load
t = load(sys.argv[1]); a, b, c = t[:, 0], t[:, 1], t[:, 2]
vol = abs(np.einsum("ij,ij->i", a, np.cross(b, c)).sum() / 6)
area = np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / 4   # one side of a thin sheet
th = vol / area if area else 0
lo, hi = t.reshape(-1, 3).min(0), t.reshape(-1, 3).max(0)
tag = "PASS" if th < 0.02 else "FAIL"
print(f"{tag} {sys.argv[2]} ({'touching' if tag == 'PASS' else 'CLASH'}: {vol:.1f} mm3, mean {th:.3f} mm thick, "
      f"at {np.round(lo, 1).tolist()} .. {np.round(hi, 1).tolist()})")
PY
}
throttle() { while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 1; done; }
for a in -16 0 25 40 51; do for tw in -40 40; do
  throttle; run "skin_lever_a${a}_tw${tw}" -D 'what="skin_lever"' -D "a=$a" -D "tw=$tw" &
done; done
throttle; run skin_pod -D 'what="skin_pod"' &
throttle; run skin_con -D 'what="skin_con"' &
for a in -16 51; do throttle; run "dressing_a$a" -D 'what="dressing"' -D "a=$a" -D "tw=40" & done
# v0.6 shell: use tools/check_clearance.py (CGAL takes hours on the big shell meshes)
wait
