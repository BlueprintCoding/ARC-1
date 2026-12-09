// Thrust plunger before / after (2026-10-31): pieces for docs/plunger/index.html, exported by
// build_plunger_viz.py. Plunger frame: X along the tube (away from the roller), Z up, tube axis at
// the origin, plunger face at X = 0 (the viewer slides it to face_gap + push).
include <../../cad/params.scad>
use <../../cad/spring.scad>

piece = "new";   // old | new | tube | roller

// pod -> plunger frame for the thrust side (inverse of on_side(-1))
module to_local() { rotate([0, 0, 90]) translate([-tube_x, 0, -tube_z]) children(); }

if (piece == "old") plunger(-1, 6);
if (piece == "new") plunger(-1, 7);
if (piece == "roller") rotate([90, 0, 0]) translate([0, 0, -roller_w / 2]) difference() {
  cylinder(d = roller_d, h = roller_w, $fn = 48);
  translate([0, 0, -1]) cylinder(d = 3, h = roller_w + 2, $fn = 24);
}
// the thrust tube, back half only (Y >= 0), so the neck can be seen inside the bore
if (piece == "tube") intersection() {
  to_local() difference() { tube_solid(-1); tube_cut(-1); }
  translate([0, 0, -9]) cube([120, 12, 18]);
}
// numbers for the viewer
echo(str("META ", face_gap, " ", roller_r, " ", piston_len, " ", thrust_spring[0], " ",
         face_gap + 3 + thrust_spring[0] + piston_len, " ", face_gap + 3 + thrust_spring[0] + piston_len + thrust_spring[1] - thrust_preload, " ",
         plunger_neck_d, " ", plunger_fillet, " ", thrust_preload, " ", lever_fwd));
