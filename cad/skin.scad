// PodWheel v0.5 - cosmetic skin: the Episode I podracer look.
//
// Bolt-on shells around the validated mechanism. Nothing here carries a load
// or touches a moving part, and every piece comes off with M3 screws.
//
//   pod_skirt      faceted fairing on each pod, replaces the flat lid      (blue PLA / PETG)
//   pod_top        armour plate on top of the skirt, removable           (blue / grey)
//   pod_armour     front and back plates on each pod, 4 per controller    (blue)
//   con_front      armour plate on the console front                      (grey)
//   con_hood       display hood over the instrument window                (grey)
//   escutcheon     square surround under VIEW, START and CIRCLE          (red / grey)
//   escutcheon_dpad  one cross-shaped surround for the 4 D-pad buttons   (amber)
//   grip_collar    metal ring on the outer end of each grip               (silk silver)
//   grip_ring      metal ring at the root of each grip                    (silk silver)
//   grip_cap       red end cap on each grip                               (red)
// The arm rivets, the pivot hub cap (arm.scad cap()) and the grip-head flange
// disc (grip.scad head_cover()) are also part of the skin.
//
// Print rules this file keeps to: slopes no steeper than 45 deg from
// vertical, every part has a flat face to print on, details only on the side
// facing up, walls >= 2.4 mm, nothing smaller than 1 mm.
//
//   part = <name above> | "all"
include <params.scad>
use <body.scad>

part = "all";
mirror_left = false;

POD_FP  = body_pod_fp();
BOSSES  = body_lid_bosses();
PANEL   = body_panel();          // [y_f, z_f, theta, L]
H = skin_fairing_h;
Z0 = pod_lid_z;

// fasteners rendered as raised details (a 5.5 mm M3 button head, or a hex)
module bolt_head(d = 5.6, h = 1.4) { cylinder(d1 = d, d2 = d - 1.0, h = h, $fn = 24); }
module hex_head(af = 5.5, h = 1.6) { cylinder(d1 = af / cos(30), d2 = af / cos(30) - 0.8, h = h, $fn = 6); }
// a groove for panel lines and paint masking
module groove(len, w = 1.0, d = 0.8) { translate([-len / 2, -w / 2, -d]) cube([len, w, d + 1]); }

// ------------------------------------------------------------ pod fairing --
function top_fp() = POD_FP;     // offset() is applied where it's used

module skirt_solid(inset) {
  hull() {
    translate([0, 0, Z0]) linear_extrude(0.01) offset(-inset) polygon(POD_FP);
    translate([0, 0, Z0 + H - 0.01]) linear_extrude(0.01) offset(-skin_fairing_in - inset) polygon(POD_FP);
  }
}
// screw columns for the top plate: inside the skirt at every height
TOP_COLS = [[102, -60], [102, 60], [160, -42], [160, 42]];

module pod_skirt() {
  difference() {
    union() {
      difference() {
        skirt_solid(0);
        translate([0, 0, -0.01]) skirt_solid(skin_wall);
        translate([0, 0, Z0 + H - 1]) linear_extrude(2) offset(-skin_fairing_in - skin_wall) polygon(POD_FP);
      }
      // base tabs over the pod's lid bosses (M3 x 8 down into them)
      for (b = BOSSES) intersection() {
        translate([0, 0, Z0]) linear_extrude(3) offset(-0.5) polygon(POD_FP);
        hull() {
          translate([b[0], b[1], Z0]) cylinder(d = 11, h = 3);
          translate([b[0] + (b[0] < 130 ? -8 : 8), b[1] + sign(b[1]) * 8, Z0]) cylinder(d = 11, h = 3);
        }
      }
      // columns the top plate screws into
      for (c = TOP_COLS) translate([c[0], c[1], Z0]) cylinder(d = 9, h = H);
    }
    for (b = BOSSES) translate([b[0], b[1], Z0 - 1]) cylinder(d = m3_clear, h = 10);
    for (c = TOP_COLS) translate([c[0], c[1], Z0 + H - 14]) cylinder(d = m3_pilot, h = 15);
    // panel line around the skirt, and louvres on the pilot-side facet
    translate([0, 0, Z0 + H * 0.45]) difference() {
      linear_extrude(1.2) offset(1) offset(-skin_fairing_in * 0.45) polygon(POD_FP);
      translate([0, 0, -1]) linear_extrude(4) offset(-skin_fairing_in * 0.45 - 0.8) polygon(POD_FP);
    }
    // louvres on the pilot-side facet, following its slope
    for (i = [0 : 4]) let(dz = 7 + i * 4.2) hull() for (dx = [0, 26])
      translate([96 + dx, -85 + skin_fairing_in * dz / H, Z0 + dz]) cube([1, 2.4, 1.6], center = true);
  }
}

module pod_top() {
  // armour plate: sits on the skirt top, 4 x M3 into the columns
  t = 3;
  difference() {
    union() {
      translate([0, 0, Z0 + H]) linear_extrude(t) offset(-skin_fairing_in) polygon(POD_FP);
      // raised armour panel with a 45 deg chamfer
      hull() {
        translate([0, 0, Z0 + H + t]) linear_extrude(0.01) offset(-skin_fairing_in - 7) polygon(POD_FP);
        translate([0, 0, Z0 + H + t + 1.6]) linear_extrude(0.01) offset(-skin_fairing_in - 8.6) polygon(POD_FP);
      }
      // bolt heads around the panel
      for (c = TOP_COLS) translate([c[0], c[1], Z0 + H + t]) bolt_head();
      for (p = [[130, -64], [130, 64], [96, 0]]) translate([p[0], p[1], Z0 + H + t]) hex_head();
    }
    for (c = TOP_COLS) translate([c[0], c[1], Z0 + H - 1]) cylinder(d = m3_clear, h = t + 4);
    // paint-mask grooves for the yellow racing stripe, and panel lines
    translate([0, 0, Z0 + H + t + 1.6]) {
      for (dy = [-9, 9]) translate([128, dy, 0]) groove(60, 1.0, 1.0);
      translate([116, 0, 0]) rotate([0, 0, 90]) groove(56, 0.8, 0.8);
    }
    // vent grille
    for (i = [0 : 5]) translate([146, -24 + i * 9.6, Z0 + H + t + 1.6 - 0.9]) cube([18, 3.2, 2], center = true);
  }
}

// ---------------------------------------------------- pod front/back plates --
module pod_armour() {
  // drawn on the +Y (front) face of the right pod; mirror for the others
  w = 64; h = 68; t = 4;           // x 86..150, z 10..78
  x0 = 86; z0 = 10;
  difference() {
    union() {
      translate([0, 85, 0]) hull() {                                   // chamfered slab
        translate([x0, 0, z0]) cube([w, 0.01, h]);
        translate([x0 + 2, t - 0.01, z0 + 2]) cube([w - 4, 0.01, h - 4]);
      }
      translate([0, 85 + t, 0]) {
        // raised horizontal rib and corner bolts
        translate([x0 + 6, -0.01, z0 + h * 0.55]) cube([w - 12, 1.4, 5]);
        for (x = skin_pod_holes_x, z = skin_pod_holes_z) translate([x, 0, z]) rotate([-90, 0, 0]) bolt_head();
      }
    }
    for (x = skin_pod_holes_x, z = skin_pod_holes_z) translate([x, 84, z]) rotate([-90, 0, 0]) cylinder(d = m3_clear, h = t + 4);
    // intake slots under the rib
    for (i = [0 : 3]) translate([x0 + 14 + i * 11, 85 + t - 0.9, z0 + 10]) cube([6, 2, 16]);
    // paint-mask stripe grooves
    for (dz = [-4, 4]) translate([x0 + w / 2, 85 + t + 0.01, z0 + h * 0.82 + dz]) rotate([-90, 0, 0]) groove(w - 8, 1.0, 1.0);
  }
}

// ------------------------------------------------------------- console --
module place_panel() { translate([0, PANEL[0], PANEL[1]]) rotate([PANEL[2], 0, 0]) children(); }

module esc_square() {
  s = skin_esc;
  hull() {
    translate([-s / 2, -s / 2, 0]) cube([s, s, 0.01]);
    translate([-s / 2 + 1.2, -s / 2 + 1.2, 1.99]) cube([s - 2.4, s - 2.4, 0.01]);
  }
}
module escutcheon() {
  // under a 16 mm button's flange, in the 0.6 mm seat in the panel
  difference() {
    esc_square();
    translate([0, 0, -1]) cylinder(d = btn_d + 0.4, h = 5);
  }
}
// The D-pad buttons are 17 mm apart, closer than the 21 mm squares, so their
// four surrounds are one part: it fills the panel's (unioned) square seats.
function dpad() = [for (b = body_buttons()) if (b[2] == "UP" || b[2] == "DOWN" || b[2] == "LEFT" || b[2] == "RIGHT") b];
function dpad_centre() = let(d = dpad()) [(d[0][0] + d[1][0] + d[2][0] + d[3][0]) / 4, (d[0][1] + d[1][1] + d[2][1] + d[3][1]) / 4];
module escutcheon_dpad() {
  // origin at the D-pad centre
  c = dpad_centre();
  difference() {
    union() for (b = dpad()) translate([b[0] - c[0], b[1] - c[1], 0]) esc_square();
    for (b = dpad()) translate([b[0] - c[0], b[1] - c[1], -1]) cylinder(d = btn_d + 0.4, h = 5);
  }
}
module escutcheons() {
  // all of them, in panel coordinates on the panel surface's seats
  for (b = body_buttons()) if (b[2] == "CIRCLE" || b[2] == "START" || b[2] == "VIEW")
    color(b[2] == "CIRCLE" ? "Red" : "DimGray") translate([b[0], b[1], panel_t - 0.6]) escutcheon();
  color("Orange") translate([dpad_centre()[0], dpad_centre()[1], panel_t - 0.6]) escutcheon_dpad();
}

module con_hood() {
  // display hood: a deep frame around the panel's raised bezel (70.6 x 42.6 at
  // its foot), deeper on the far side, where a 45 deg brow shades the screen.
  // Origin = bezel centre on the panel surface; +y = up the panel.
  ht = 9;
  x1 = 40; s0 = -26; s1 = 34;      // walls 4.7 mm at the foot, 3.2 at the lip
  difference() {
    union() {
      hull() {
        translate([-x1, s0, 0]) cube([2 * x1, s1 - s0, 0.01]);
        translate([-x1 + 1.5, s0 + 1.5, ht - 0.01]) cube([2 * x1 - 3, s1 - s0 - 3, 0.01]);
      }
      hull() {                                   // the brow, overhanging at 45 deg
        translate([-x1 + 1.5, 22.5, ht - 0.01]) cube([2 * x1 - 3, s1 - 1.5 - 22.5, 0.01]);
        translate([-x1 + 6, 17.5, ht + 5]) cube([2 * x1 - 12, 25 - 17.5, 0.01]);
      }
      for (sx = [-1, 1]) translate([sx * (x1 - 6), s0 + 6, ht]) hex_head(4.5, 1.2);
    }
    translate([-35.3, -21.3, -1]) cube([70.6, 42.6, ht + 2]);                 // around the bezel
    for (sx = [-1, 1]) translate([sx * skin_hood_hole_x, skin_hood_hole_s, -1]) {
      cylinder(d = m3_clear, h = 30);
      translate([0, 0, 6]) cylinder(d = 6.0, h = 20);   // M3 button head (5.7) sunk in the brow: 2.3 / 2.9 mm walls
    }
  }
}

module con_front() {
  // armour plate on the console's front face (tilted back atan(10 / 42))
  a = atan(10 / 42);
  w = 100; h = 30; t = 3.5;
  zs = 6 / cos(a);                   // local z of the plate bottom
  translate([0, -75, 0]) rotate([-a, 0, 0]) difference() {
    union() {
      hull() {
        translate([-w / 2, -0.01, zs]) cube([w, 0.01, h]);
        translate([-w / 2 + 2, -t, zs + 2]) cube([w - 4, 0.01, h - 4]);
      }
      // centre intake: three raised fins
      for (i = [-1 : 1]) translate([i * 9 - 2, -t - 1.4, zs + 6]) cube([4, 1.41, h - 12]);
      for (sx = [-1, 1]) translate([sx * skin_con_hole_x, -t, skin_con_hole_z / cos(a)]) rotate([90, 0, 0]) bolt_head();
    }
    for (sx = [-1, 1]) translate([sx * skin_con_hole_x, 1, skin_con_hole_z / cos(a)]) rotate([90, 0, 0]) cylinder(d = m3_clear, h = t + 4);
    // side vents
    for (sx = [-1, 1], i = [0 : 3]) translate([sx * 30 - 1.5 + (sx > 0 ? 0 : 0), -t - 0.5, zs + 6 + i * 5]) cube([12, 2, 2.2], center = false);
  }
}

// --------------------------------------------------------------- grips --
// grip.scad grip(): outer flange d44 over its last 6 mm, inner flange d46 over its first 4 mm
module grip_collar() {
  difference() {
    union() {
      cylinder(d = 50, h = 6);
      for (a = [0 : 45 : 359]) rotate([0, 0, a]) translate([24.5, -1.5, 1]) cube([2.7, 3, 4]);   // overlaps the ring: manifold
    }
    translate([0, 0, -1]) cylinder(d = 44.5, h = 8);
    for (z = [0, 6]) translate([0, 0, z]) rotate_extrude() translate([25, 0]) circle(r = 1);   // soft chamfers
  }
}

module grip_ring() {
  difference() {
    cylinder(d = 53, h = 3.6);
    translate([0, 0, -1]) cylinder(d = 46.5, h = 6);
    for (a = [0 : 30 : 359]) rotate([0, 0, a]) translate([26.5, 0, -1]) cylinder(d = 1.6, h = 6, $fn = 12);
  }
}

// v0.6: a silver turbine nozzle on the grip's outer end instead of the red cap
// (glued on the flat end; prints upright, narrowing upward)
module grip_nozzle() difference() {
  union() {
    cylinder(d1 = 40, d2 = 36, h = 8);
    translate([0, 0, 8]) cylinder(d1 = 36, d2 = 30, h = 10);
  }
  translate([0, 0, 10]) cylinder(d = 22, h = 10);
  for (z = [3, 6]) translate([0, 0, z]) rotate_extrude() translate([19.6 - z * 0.25, 0]) circle(r = 0.6, $fn = 8);
}

module grip_cap() {
  // glued on the grip's flat outer end; reads as the red cap of the concept
  union() {
    cylinder(d = 40, h = 2.4);
    translate([0, 0, 2.4]) cylinder(d1 = 30, d2 = 26, h = 3);
    translate([0, 0, 5.4]) cylinder(d1 = 22, d2 = 18, h = 2.2);
  }
}

// --------------------------------------------------------------- preview --
module skin_preview() {
  for (m = [0, 1]) mirror([m, 0, 0]) {
    color("SteelBlue") pod_skirt();
    color("LightSlateGray") pod_top();
    color("SteelBlue") pod_armour();
    color("SteelBlue") mirror([0, 1, 0]) pod_armour();
  }
  color("DimGray") con_front();
  color("DimGray") place_panel() translate([body_bezel()[0], body_bezel()[1], panel_t]) con_hood();
  place_panel() escutcheons();
}

module place() { if (mirror_left) mirror([1, 0, 0]) children(); else children(); }

// print orientations (flat face on the bed, details up)
if (part == "pod_skirt")   place() translate([0, 0, -Z0]) pod_skirt();
if (part == "pod_top")     place() translate([0, 0, -Z0 - H]) pod_top();
if (part == "pod_armour")  place() rotate([90, 0, 0]) translate([0, -85, 0]) pod_armour();       // outer face up; mirror_left = the "B" plate
if (part == "con_front")   con_front_flat();
if (part == "con_hood")    con_hood();
if (part == "escutcheon")  escutcheon();
if (part == "escutcheon_dpad") escutcheon_dpad();
if (part == "grip_collar") grip_collar();
if (part == "grip_ring")   grip_ring();
if (part == "grip_cap")    grip_cap();
if (part == "grip_nozzle") grip_nozzle();
if (part == "all")         skin_preview();

module con_front_flat() {
  a = atan(10 / 42);
  rotate([-90, 0, 0]) rotate([a, 0, 0]) translate([0, 75, 0]) con_front();             // outer face up; mirror_left = the "B" plate
}

// accessors
function skin_top_cols() = TOP_COLS;
