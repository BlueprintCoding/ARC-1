#!/usr/bin/env bash
# Export every printable part to stl/ . Needs OpenSCAD on the PATH
# (or set OPENSCAD=/path/to/openscad).
set -euo pipefail
cd "$(dirname "$0")/.."
OPENSCAD="${OPENSCAD:-openscad}"
mkdir -p stl

ex() {  # file part outname [extra -D]
  local file=$1 part=$2 out=$3; shift 3
  echo "-> stl/$out.stl"
  "$OPENSCAD" -q -o "stl/$out.stl" -D "part=\"$part\"" "$@" "cad/$file.scad"
}

for side in right left; do
  m=$([ $side = left ] && echo true || echo false)
  ex body pod      "pod_$side"      -D "mirror_left=$m"
  ex body pod_lid  "pod_lid_$side"  -D "mirror_left=$m"
  ex body gate_insert "gate_insert_$side" -D "mirror_left=$m"   # v0.7: bolt-on afterburner gate
  ex arm  arm      "arm_$side"      -D "mirror_left=$m"
  ex arm  coupler  "coupler_$side"  -D "mirror_left=$m"
  ex arm  coupler  "coupler_as5600_$side" -D "mirror_left=$m" -D 'sensor="as5600"'
  ex grip head     "grip_head_$side" -D "mirror_left=$m"
  ex grip grip     "grip_$side"     -D "mirror_left=$m"
  ex grip head_cover "grip_head_cover_$side" -D "mirror_left=$m"   # v0.7: the cap is handed (a slice of the head)
  ex spring crank  "crank_$side"    -D "mirror_left=$m"
  ex shell cheek    "shell_cheek_$side"   -D "mirror_left=$m"   # left = D-pad, right = Circle/View/Start
  ex shell nacelle  "shell_nacelle_$side" -D "mirror_left=$m"
done
# v0.6 shell: the "arch bridge" look (cad/shell.scad)
ex shell bridge      "shell_bridge"
ex shell roof_plate  "shell_roof_plate"       # grey
ex shell bezel       "shell_bezel"            # silver
ex shell screen      "shell_screen_insert"    # black
ex shell guard       "shell_arm_guard"        # red
ex shell surround_sq "shell_surround_sq_x5"   # 4 orange (D-pad), 1 red (Circle)
ex shell surround_rd "shell_surround_rd_x2"   # blue (View, Start)
ex shell knob        "shell_knob_x2"          # dark
ex shell link        "shell_link_x4"          # joins the bridge to the cheeks
# grip dressing (shared with v0.5)
ex skin grip_collar  "grip_collar_x2"         # silver
ex skin grip_ring    "grip_ring_x2"           # red in v0.6
ex skin grip_nozzle  "grip_nozzle_x2"         # silver
# v0.5 skin and Bluejet flip cover, superseded by the v0.6 shell: SKIN_V05=1
if [ "${SKIN_V05:-0}" = 1 ]; then
  for side in right left; do
    m=$([ $side = left ] && echo true || echo false)
    ex skin pod_skirt "skin_pod_skirt_$side" -D "mirror_left=$m"
    ex skin pod_top   "skin_pod_top_$side"   -D "mirror_left=$m"
  done
  ex skin pod_armour  "skin_pod_armour_A_x2"                       # right front + left back
  ex skin pod_armour  "skin_pod_armour_B_x2" -D "mirror_left=true"  # right back + left front
  ex skin con_front   "skin_console_front"
  ex skin con_hood    "skin_console_hood"
  ex skin escutcheon  "skin_escutcheon_x4"     # 1 red CIRCLE, 2 grey VIEW/START, 1 spare
  ex skin escutcheon_dpad "skin_escutcheon_dpad"  # amber
  ex skin grip_cap    "skin_grip_cap_x2"
  ex body arm_base    "bluejet_cover_base"
  ex body arm_hood    "bluejet_cover_hood"
fi
ex spring plunger_thrust "plunger_thrust_x2"
ex spring plunger_brake  "plunger_brake_x2"
ex spring seat           "spring_seat_x8"      # 4 needed with the thrust and gate seats below (brake + idle click)
ex spring seat_thrust    "spring_seat_thrust_x2"   # 2026-12-12: the thrust tube's seat (thrust_seat_t)
ex spring seat_gate      "spring_seat_gate_x2"     # 2026-12-12: the gate insert's seat (gate_seat_t)
ex spring preload_stop   "preload_stop_x2"   # 2026-10-29: thrust preload limit, one per side
ex spring click          "click_plunger_x4"     # 2 idle click + 2 afterburner gate (v0.6)
ex spring click_legs     "click_legs_x4"        # 2026-10-23: same, with guide legs (idle click + gate)
ex grip motor_sleeve     "motor_sleeve_x2"
ex arm  cap        "arm_cap_x2"
ex arm  spacer     "spacer_x2"
ex arm  ring       "crank_ring_x2"        # v0.7: crank -> bearing 1
ex body bulkhead   "bulkhead_x2"          # v0.7: slides into rails in the pod, same part both sides
ex arm  friction_ring "friction_ring_x2"     # optional: friction mode, TPU
ex arm  sensor_plate  "as5600_plate_x2"      # optional: AS5600 levers
ex grip retainer   "grip_retainer_x2"
ex grip pot_hub    "pot_hub_x2"            # 2026-10-24: PETG hub on the twist pot shaft, in the TPU grip
ex grip twist_shims "twist_shims"          # 2026-10-24: preload shims for the twist springs (3 pairs)
ex body console    "console"
ex body panel_lid  "console_lid"          # v0.6: plain lid, the controls are in the shell
ex body panel      "console_panel"        # light build (no shell): button panel, replaces console_lid
ex body usb_base   "usb_base"             # USB strain relief, straddles the Pro Micro stops
ex body usb_cap    "usb_cap"
echo "done"
