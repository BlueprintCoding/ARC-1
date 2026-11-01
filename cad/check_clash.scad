// PodWheel v0.5 - interference checks. Each case renders the INTERSECTION of
// two groups of parts; an empty result ("Current top level object is empty")
// means no clash. Run every case with tools/check_clash.sh.
//   what = "skin_lever"  pod skin vs the moving lever at angle a, twist tw
//          "skin_pod"    pod skin vs the pod body (must only touch faces)
//          "skin_con"    console front + hood vs the console, panel and escutcheons
//          "dressing"    grip collar / ring / cap vs the grip head and arm (the
//                        grip itself is their intended glue fit)
//   v0.6 shell (needs build/v06/asm_*.stl, from cad/shell.scad part="asm_...")
//          "shell_lever" one shell part (piece) vs the moving lever (v0.6 dressing)
//          "shell_mech"  one shell part (piece) vs the pods, lids, console and panel
//   Each piece is checked on its own: CGAL can't union parts that share seam faces.
include <params.scad>
use <body.scad>
use <arm.scad>
use <grip.scad>
use <skin.scad>
use <assembly.scad>

what = "skin_lever";
a = 0;
tw = 0;
piece = "cheek_r";               // bridge | cheek_r | cheek_l | nacelle
assert(is_string(what) && search([what], ["skin_lever", "skin_pod", "skin_con", "dressing", "shell_lever", "shell_mech"])[0] != [], str("unknown case: ", what));

module pod_skin() {
  pod_skirt();
  pod_top();
  pod_armour();
  mirror([0, 1, 0]) pod_armour();
}

module lever(a, tw) {
  arm_preview(a);
  translate([0, 0, piv_z]) rotate([-a, 0, 0]) translate([arm_cx, arm_top[0], arm_top[1]]) {
    grip_preview(tw);
    grip_dressing(tw);
  }
}

if (what == "skin_lever") intersection() { pod_skin(); lever(a, tw); }
if (what == "skin_pod")   intersection() { pod_skin(); pod(); }
if (what == "skin_con")   intersection() {
  con_front_and_hood();
  union() { console(); panel(); }
}
if (what == "dressing")   intersection() {
  translate([0, 0, piv_z]) rotate([-a, 0, 0]) translate([arm_cx, arm_top[0], arm_top[1]]) grip_dressing(tw);
  union() { arm_preview(a); translate([0, 0, piv_z]) rotate([-a, 0, 0]) translate([arm_cx, arm_top[0], arm_top[1]]) head(); }
}

module shell_mesh() import(str("../build/v06/asm_", piece, ".stl"));
module lever_v06(a, tw) {
  arm_preview(a);
  translate([0, 0, piv_z]) rotate([-a, 0, 0]) translate([arm_cx, arm_top[0], arm_top[1]]) {
    grip_preview(tw);
    translate([head_x1 + 0.5, 0, grip_z]) rotate([tw, 0, 0]) rotate([0, 90, 0]) {
      translate([0, 0, -0.3]) grip_ring();
      translate([0, 0, grip_len() - 6]) grip_collar();
      translate([0, 0, grip_len()]) grip_nozzle();
    }
  }
}
if (what == "shell_lever") intersection() { shell_mesh(); lever_v06(a, tw); }
if (what == "shell_mech")  intersection() {
  shell_mesh();
  union() { for (m = [0, 1]) mirror([m, 0, 0]) { pod(); pod_lid(); } console(); panel(); }
}

module con_front_and_hood() {
  y_f = body_panel()[0]; z_f = body_panel()[1]; th = body_panel()[2];
  con_front();
  translate([0, y_f, z_f]) rotate([th, 0, 0]) translate([body_bezel()[0], body_bezel()[1], panel_t]) con_hood();
}
