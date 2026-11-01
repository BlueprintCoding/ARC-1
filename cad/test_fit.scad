// PodWheel - test-fit coupon (print this before the pods: ~1 h, ~25 g PETG)
// Every critical fit in 2-3 sizes, printed in the same orientation as the
// real part, so a bad fit costs an hour instead of a 14 h pod.
// The size the CAD uses now is the middle one (marked with a dot).
//
//   wall  (stands up, like the pod's outer wall: bearing axis horizontal)
//     608 pockets   22.00 / 22.15* / 22.30          -> body.scad bearing_od + 0.15
//   plate (flat, like the arm and coupler: hole axis vertical)
//     M8 bolt       8.2 / 8.4* / 8.6                -> arm.scad bolt_d + 0.4
//     M8 hex pocket 13.3 AF* under the 8.4 hole     -> arm.scad m8_head_af + 0.3
//     pot shaft     6.0 / 6.2* / 6.4, M3 grub pilot -> arm.scad / grip.scad pot_shaft_d + 0.2
//     pot bushing   7.4* (pot wall)                 -> pot_bushing_d + 0.4
//     ARM toggle    6.4* / 6.6                      -> params arm_bush_d
//     M5 nut trap   8.1 AF*, M4 nut 7.2 AF*, M3 pilot 2.6* (self-tapping)
include <params.scad>

part = "all";   // "wall" | "plate" | "all"

lbl = 0.6;      // label emboss height

module label(t, s = 4) linear_extrude(lbl) text(t, size = s, halign = "center", valign = "center", font = "Liberation Sans:style=Bold");
module dot() cylinder(d = 2, h = lbl, $fn = 16);

// --- bearing wall: 10 mm like outer_wall, pockets 7 deep from the front ----
module wall() {
  ds = [22.00, 22.15, 22.30];
  w = 28; h = 34; t = outer_wall; cz = 17;
  difference() {
    cube([w * 3, t, h]);
    for (i = [0 : 2]) translate([w * i + w / 2, 0, cz]) rotate([-90, 0, 0]) {
      translate([0, 0, -1]) cylinder(d = ds[i], h = bearing_w + 1, $fn = 128);
      cylinder(d = 16, h = t + 1);                      // through: push the bearing back out
    }
  }
  // labels on the top face: hundredths over 22 mm
  for (i = [0 : 2]) translate([w * i + w / 2, t / 2, h]) {
    translate([-3, 0, 0]) label(str(round((ds[i] - 22) * 100)), 3.5);
    if (i == 1) translate([5, 0, 0]) dot();
  }
}

// --- flat plate: 18 mm thick under the M8 row (= arm_t), 12 elsewhere ------
module plate() {
  W = 96; D = 52; T = 12;
  m8  = [8.2, 8.4, 8.6];
  pot = [6.0, 6.2, 6.4];
  difference() {
    union() {
      cube([W, D, T]);
      translate([0, 0, 0]) cube([W, 18, arm_t]);        // M8 row at arm thickness
    }
    // M8 bolt holes, hex pocket under the middle one (bolt head from below, like the arm)
    for (i = [0 : 2]) translate([16 + i * 22, 9, -1]) {
      cylinder(d = m8[i], h = arm_t + 2, $fn = 64);
      if (i == 1) cylinder(d = (m8_head_af + 0.3) / cos(30), h = 1 + 5.5, $fn = 6);
    }
    // pot shaft sockets, 12 deep, M3 pilot from the front edge to each
    for (i = [0 : 2]) translate([16 + i * 22, 32, -1]) {
      cylinder(d = pot[i], h = T + 2, $fn = 64);
    }
    for (i = [0 : 2]) translate([16 + i * 22, 18 - 0.01, T - 5]) rotate([-90, 0, 0]) cylinder(d = m3_pilot, h = 14, $fn = 24);
    // pot bushing hole
    translate([82, 32, -1]) cylinder(d = pot_bushing_d + 0.4, h = T + 2, $fn = 48);
    // ARM toggle bushing 6.4 / 6.6
    for (i = [0 : 1]) translate([16 + i * 22, 46, -1]) cylinder(d = [6.4, 6.6][i], h = T + 2, $fn = 48);
    // nut traps from the top, with a clearance hole through
    translate([60, 46, T - m5_nut_h]) cylinder(d = m5_nut_af / cos(30), h = m5_nut_h + 1, $fn = 6);
    translate([60, 46, -1]) cylinder(d = m5_clear, h = T + 2, $fn = 32);
    translate([76, 46, T - 3.2]) cylinder(d = m4_nut_af / cos(30), h = 4.2, $fn = 6);
    translate([76, 46, -1]) cylinder(d = m4_clear, h = T + 2, $fn = 32);
    translate([89, 46, T - 10]) cylinder(d = m3_pilot, h = 11, $fn = 24);
  }
  // labels
  for (i = [0 : 2]) {
    translate([16 + i * 22 - 7, 9, arm_t]) rotate(90) label(str(m8[i]), 3);
    translate([16 + i * 22 + 8, 32, T]) rotate(90) label(str(pot[i]), 3);
  }
  translate([16 + 22 + 6, 15, arm_t]) dot();             // 8.4 = current
  translate([16 + 22, 32 + 6, T]) dot();                 // 6.2 = current
  translate([16, 46 + 5, T]) dot();                      // 6.4 = current
  translate([82, 38.8, T]) label("7.4", 3);
  translate([16 + 11, 46, T]) label("T", 3);
  translate([68, 46, T]) label("5", 3);
  translate([83, 46, T]) label("4", 3);
}

if (part == "wall")  wall();
if (part == "plate") plate();
if (part == "all") { plate(); translate([6, 62, 0]) wall(); }
