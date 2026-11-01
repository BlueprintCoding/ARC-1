// PodWheel v0.5 - full assembly preview (not for printing).
//   lever_l / lever_r : lever angles (deg, -15 .. 50, gate at 40)
//   twist             : grip twist (deg)
//   explode           : 0 = assembled, 1 = exploded view
//   skin              : true = the podracer shells, false = the bare mechanism
include <params.scad>
use <body.scad>
use <arm.scad>
use <grip.scad>
use <spring.scad>
use <skin.scad>

lever_l = 25;
lever_r = 10;
twist   = 0;
explode = 0;
skin    = true;

E = explode;
module up(z) { translate([0, 0, z * E]) children(); }
module out(x) { translate([x * E, 0, 0]) children(); }

module grip_dressing(tw) {
  // collar, root ring and red cap on the grip (they twist with it)
  translate([head_x1 + 0.5, 0, grip_z]) rotate([tw, 0, 0]) rotate([0, 90, 0]) {
    color("Silver") translate([0, 0, -0.3]) out(0) grip_ring();
    color("Silver") translate([0, 0, grip_len() - 6]) translate([0, 0, 30 * E]) grip_collar();
    color("Red") translate([0, 0, grip_len()]) translate([0, 0, 45 * E]) grip_cap();
  }
}

module side(angle, tw) {
  color("DimGray") pod();
  if (skin) {
    color("SteelBlue") up(70) pod_skirt();
    color("LightSlateGray") up(120) pod_top();
    color("SteelBlue") translate([0, 40 * E, 0]) pod_armour();
    color("SteelBlue") translate([0, -40 * E, 0]) mirror([0, 1, 0]) pod_armour();
  } else {
    color("SlateGray") pod_lid();
  }
  out(60) arm_preview(angle);
  spring_preview(angle);
  out(60) translate([0, 0, piv_z]) rotate([-angle, 0, 0]) translate([arm_cx, arm_top[0], arm_top[1]]) {
    grip_preview(tw);
    if (skin) grip_dressing(tw);
  }
}

side(lever_r, twist);
mirror([1, 0, 0]) side(lever_l, twist);
color("DimGray") console();
color("Silver") up(40) panel();
color("Red") up(40) arm_cover(0);
if (skin) {
  y_f = body_panel()[0]; z_f = body_panel()[1]; th = body_panel()[2];
  color("DimGray") translate([0, -30 * E, 0]) con_front();
  translate([0, 0, 70 * E]) translate([0, y_f, z_f]) rotate([th, 0, 0]) {
    color("DimGray") translate([body_bezel()[0], body_bezel()[1], panel_t]) con_hood();
    escutcheons();
  }
}
