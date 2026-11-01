// Moving parts of the RIGHT lever, exported at lever angle 0 and twist 0 in
// assembly coordinates, for tools/check_clearance.py (which turns them through
// the lever travel and the grip twist itself).
//   part = "lever_arm"   arm + pivot cap         (turns with the lever)
//          "lever_head"  grip head + head cover  (turns with the lever)
//          "lever_grip"  grip + v0.6 dressing    (turns with the lever and twists)
include <params.scad>
use <arm.scad>
use <grip.scad>
use <skin.scad>

part = "lever_arm";

module at_top() translate([arm_cx, arm_top[0], arm_top[1]]) children();

if (part == "lever_arm") {
  arm();
  translate([arm_x0 + arm_t - 2, 0, piv_z]) rotate([0, 90, 0]) cap();
}
if (part == "lever_head") at_top() {
  head();
  head_cover();
}
if (part == "lever_grip") at_top() translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) {
  rotate([0, 0, 90]) grip();
  translate([0, 0, -0.3]) grip_ring();
  translate([0, 0, grip_len() - 6]) grip_collar();
  translate([0, 0, grip_len()]) grip_nozzle();
}
