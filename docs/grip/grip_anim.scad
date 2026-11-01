// PodWheel grip v0.7: the pieces of the right grip in the head frame (assembled),
// one per `piece`, for the 3D check page (docs/grip/build_grip_viz.py).
// Head frame: +X outboard (grip), -Y pilot side, +Z up, arm top flat at z = 0.
include <../../cad/params.scad>
use <../../cad/arm.scad>
include <../../cad/grip.scad>

part = "none";
piece = "";
$fn = 40;

module socket_screw(d, l, hd, hh) {   // along +Z from the head's underside
  translate([0, 0, -hh]) difference() { cylinder(d = hd, h = hh); translate([0, 0, hh * 0.4]) cylinder(d = d * 0.55, h = hh, $fn = 6); }
  cylinder(d = d, h = l);
}
module nut(af, h, d) difference() { cylinder(d = af / cos(30), h = h, $fn = 6); translate([0, 0, -1]) cylinder(d = d, h = h + 2); }
// 16 mm stainless button, panel face at z = 0, pressing along -Z, panel t thick
module button(t) {
  cylinder(d = 19, h = 1.2);                                   // ring
  translate([0, 0, 1.2]) cylinder(d = 12, h = 1);              // cap
  translate([0, 0, -btn_depth]) cylinder(d = 16, h = btn_depth);
  translate([0, 0, -t - 3]) nut(19, 3, 16);
  for (y = [-3, 3]) translate([-0.5, y - 1, -btn_depth - 4]) cube([1, 2, 4]);
}
module along_x(x, y, z) translate([x, y, z]) rotate([0, 90, 0]) children();

if (piece == "arm")    translate([-arm_cx, -arm_top[0], -piv_z - arm_top[1]]) intersection() {
                         arm(); translate([0, 0, piv_z + arm_top[1] - 60]) cube([400, 400, 120], center = true); }
if (piece == "head")   head();
if (piece == "cap")    head_cover();
if (piece == "thumb")  translate([head_x0, thumb[0], thumb[1]]) rotate([0, -90, 0]) button(4);
if (piece == "trigger") translate([trigger[0], front_flat, trigger[1]]) rotate([-90, 0, 0]) button(4);
if (piece == "capscrews") for (a = cap_scr_a) let(p = cap_scr(a)) along_x(head_x0 + 3, p[0], p[1]) socket_screw(3, 10, 5.5, 3);
if (piece == "neckback")  translate([0, -neck_scr_seat[0], neck_scr_z]) rotate([-90, 0, 0]) socket_screw(3, 12, 5.5, 3);
if (piece == "neckfront") translate([0, neck_scr_seat[1], neck_scr_z]) rotate([90, 0, 0]) socket_screw(3, 12, 5.5, 3);
if (piece == "grip")   translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) rotate([0, 0, 90]) grip();
if (piece == "retainer") along_x(head_x1 + axle_len, 0, grip_z) rotate([0, 0, 90]) retainer();
if (piece == "retscrews") for (s = [-1, 1]) along_x(head_x1 + axle_len + retainer_t, s * (axle_od + axle_id) / 4, grip_z) socket_screw(3, 10, 5.5, 3);
// twist pot: body in the axle tip, its board in the slot underneath, bushing + shaft out through the retainer
if (piece == "pot") {
  tip = head_x1 + axle_len;
  along_x(tip - 7, 0, grip_z) cylinder(d = 16.3, h = 7);
  translate([tip - 7, -14.83 / 2, grip_z - 8.17 - 4.3]) cube([1.6, 14.83, 4.3 + 6]);   // board, 4.3 past the body
  along_x(tip, 0, grip_z) { cylinder(d = 7, h = pot_bushing_len); cylinder(d = 6, h = pot_shaft_len); }
  along_x(tip + retainer_t, 0, grip_z) nut(10, 2, 7);
}
// twist springs: one in each end of the arc groove on the head face, each behind a shim (the
// 2.5 mm one shown), squeezed between the shim and the grip's tab
shim_t = twist_shims[1];
spring_l = spring_r * (spring_arc / 2) * PI / 180 - tab_w / 2 - shim_t;
if (piece == "springs") for (s = [-1, 1]) translate([head_x1 - groove_d + 2.9, 0, grip_z])
  rotate([s * (spring_arc / 2 - (shim_t + spring_l / 2) / spring_r * 180 / PI), 0, 0]) translate([0, 0, spring_r]) rotate([90, 0, 0])
    linear_extrude(height = spring_l, twist = 360 * 5, slices = 120, center = true) translate([2.5, 0]) circle(d = 0.6, $fn = 8);
if (piece == "shims") for (s = [-1, 1]) translate([head_x1 - groove_d, 0, grip_z]) rotate([s * spring_arc / 2, 0, 0])
  translate([0, s > 0 ? 0 : -shim_t, spring_r - 2.75]) cube([5, shim_t, 5.5]);
// PETG pot hub at the grip's closed end and its M3 x 3 grub, in the grip frame
module in_grip() translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) rotate([0, 0, 90])
  translate([0, 0, axle_len - 0.9 + retainer_t + 5.4]) children();
if (piece == "hub") in_grip() pot_hub();
if (piece == "hubgrub") in_grip() translate([0, 0, hub_grub_z()]) rotate([0, 90, 0]) translate([0, 0, pot_shaft_d / 2]) cylinder(d = 3, h = 3);
