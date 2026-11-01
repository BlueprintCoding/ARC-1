// PodWheel build guide: the extra pieces the step drawings need that the
// marketing models (marketing/exploded.scad, marketing/parts.scad) don't have.
// Right side, pod frame (= assembly frame), lever at idle.
//   docs/guide/render_steps.sh exports them to docs/guide/build/hw/<part>.stl
include <../../cad/params.scad>
use <../../cad/body.scad>
use <../../cad/spring.scad>

part = "";
$fn = 40;

module helix(d, wire, len, coils) {
  linear_extrude(height = len, twist = 360 * coils, slices = coils * 24)
    translate([d/2 - wire/2, 0]) circle(d = wire, $fn = 10);
}
module hexagon(af, h) { cylinder(d = af / cos(30), h = h, $fn = 6); }
module screw(d, len, head_d, head_h) {         // socket head, along +Z from the head's underside
  translate([0, 0, -head_h]) difference() { cylinder(d = head_d, h = head_h); translate([0, 0, -0.5]) cylinder(d = d * 0.5, h = head_h * 0.6, $fn = 6); }
  cylinder(d = d, h = len);
}

// ---- afterburner gate: local frame along the housing axis (+Y outward)
gate_x  = arm_x0 + 1.5 + (gate_cam_w - 1.5) / 2;
gp_base = gate_r_stop + 18;
gp_seat = gp_base - 6 + gate_spring[0] - gate_spring[1];
gp_end  = gp_seat + 3 + 8;
module at_gate() translate([0, 0, piv_z]) rotate([gate_phi, 0, 0]) children();
if (part == "gate_spring") at_gate() translate([gate_x, gp_base - 6, 0]) rotate([-90, 0, 0]) helix(7.5, 1.1, gp_seat - gp_base + 6, 5);
if (part == "gate_seat")   at_gate() translate([gate_x, gp_seat, 0]) rotate([-90, 0, 0]) cylinder(d = 7.4, h = 3);
if (part == "gate_screw")  at_gate() translate([gate_x, gp_end + 5, 0]) rotate([90, 0, 0]) screw(5, 25, 8.5, 5);
if (part == "gate_nut")    at_gate() translate([gate_x, gp_end - 2 - 4, 0]) rotate([-90, 0, 0])
  difference() { hexagon(8, 4); translate([0, 0, -1]) cylinder(d = 5, h = 6); }

// ---- console
module on_panel(p, z = 0) { place_top() translate([p[0], p[1], z]) children(); }
// MTS-102 mini toggle: body under the panel, M6 bushing through it and the guard, nut, bat lever (up = armed)
if (part == "toggle") on_panel(body_arm_ps()) {
  translate([-6.5, -4, -11]) cube([13, 8, 11]);
  cylinder(d = 6, h = panel_t + 3 + 6);
  translate([0, 0, panel_t + 3]) difference() { hexagon(8, 2); translate([0, 0, -1]) cylinder(d = 6, h = 4); }
  translate([0, 0, panel_t + 9]) rotate([-20, 0, 0]) cylinder(d1 = 2.6, d2 = 3.2, h = 12);
}
// PCF8574 I/O module, beside the Arduino
if (part == "pcf") translate([16, con_y1 - con_wall - 48, con_floor + 3]) {
  cube([16, 38, 1.6]);
  translate([4, 12, 1.6]) cube([8, 12, 2]);
  for (y = [3 : 2.54 : 35]) translate([1, y, 1.6]) cube([1.2, 1.2, 6]);
}
// rubber feet and the desk clamp are drawn in the page, not here

// ---- the coupler's lock: M3 x 3 grub, down the 5 mm hole in the rim onto the bolt thread
if (part == "lockscrew") translate([coupler_lock_x, -4, piv_z]) rotate([90, 0, 0]) difference() {
  cylinder(d = 3, h = 3, $fn = 20); translate([0, 0, 2]) cylinder(d = 1.7, h = 2, $fn = 6);
}
