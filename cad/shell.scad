// PodWheel v0.6 - "arch bridge" outer shell (direction A), printable.
//
// One continuous outer skin over the unchanged mechanism, hollowed to WALL,
// with everything that would touch the pods or the console cut away (CLR),
// then split into a bridge and two cheeks along the bridge's side planes.
// The three join into one rigid shell upside down on the bench (link plates
// inside), and the whole shell then bolts down through the pod lids. It hangs
// from those bolts; its rims stop 0.5 mm above the pods' feet plane.
//
// Keep-outs: pods x 78..185, y +-85, z 0..100 (lid on); console x +-78,
// y +-75, z <= 89; arms at x 186.6..204.6, cap to x 217; desk ears
// x 184..217, |y| <= 22, z <= 22. The outer nacelles start at x 222.
//
//   part = "preview"     all parts in place, coloured
//          "bridge"      centre housing                     blue    roof down
//          "cheek"       right cheek (mirror_left = left)   blue    on its seam face
//          "nacelle"     outer pod + foot + rails           blue    on its base, ~8 % infill
//          "roof_plate"                                     grey    flat
//          "bezel"       screen frame                       silver  flat
//          "screen"      screen insert, OLED window         black   face down
//          "guard"       ARM toggle guard                   red     on its back
//          "surround_sq" square button surround             orange x4, red x1
//          "surround_rd" round button surround              blue x2
//          "knob"        dummy knob for the control strip   dark x2
//          "link"        joint plate, bridge to cheek       any x4
include <params.scad>
use <body.scad>

part = "preview";
mirror_left = false;
arm_up = true;                   // ARM toggle position in the preview

WALL = 2.4;                      // shell wall
CLR  = 1.0;                      // clearance to the mechanism
Z0   = 0.5;                      // shell rims: just above the pods' feet plane

SHELL = [0.42, 0.52, 0.64];
GREY  = [0.55, 0.58, 0.62];
DARK  = [0.17, 0.18, 0.21];
YEL   = [0.93, 0.74, 0.20];
GLASS = [0.20, 0.28, 0.36];

// ================================================================ geometry ==
// Bridge: a (y, z) profile swept across x, the sides drawn in from BR_W0 at
// the desk to BR_W1 at the roof. It prints roof down, so the roof is flat and
// every face that then faces down is at 45 deg or steeper.
BR_W0 = 104;  BR_W1 = 92;  BR_H = 140;
BR_PROF  = [[-108, 0], [-108, 42], [-92, 126], [-84, BR_H], [52, BR_H], [90, 102], [90, 0]];   // 218 deep: fits a 220 bed with 2 mm spare
BR_STRIP = [[-120, 0], [-120, 28], [-108, 40], [-100, 40], [-100, 0]];    // control strip, proud of the screen
function br_side(z) = BR_W0 - (BR_W0 - BR_W1) * z / BR_H;   // the seam with the cheeks
SCREEN_LEAN = atan(16 / 84);
function scr_y(z) = -108 + (z - 42) * tan(SCREEN_LEAN);
SCR_Z = 84;                      // screen centre height
BEZ = [152, 76];  WIN = [136, 60];  BEZ_HOLES = [72, 34];
ROOF_HOLES = [[-66, -62], [66, -62], [-66, 18], [66, 18]];
USB = [0, 90, 10];               // console's USB port, behind the rear wall

// Cheek: a profile at x = CH_XI (inside the bridge) hulled to one at x = CH_XO
// (the pod's outer wall), top falling from CH_ZI to CH_ZO. Its front face is
// one plane leaning back CH_LEAN. The two outer corners are cut at 45 deg in
// plan, so the cheek prints standing on its seam face with no overhang.
CH_XI = 90;   CH_XO = 185;
CH_ZI = 130;  CH_ZO = 110;
CH_LEAN = atan(0.18);
function ch_y(z) = -128 + 0.18 * z;
CH_REAR = 90;
CH_CF = 280;                     // front corner: x - y <= CH_CF
CH_CR = 271;                     // rear corner:  x + y <= CH_CR
function ch_prof(zt, rd) = [[ch_y(0), 0], [ch_y(zt - 10), zt - 10], [ch_y(zt - 10) + 12, zt],
                            [60, zt], [CH_REAR, zt - rd], [CH_REAR, 0]];
function ch_top(x) = CH_ZI + (CH_ZO - CH_ZI) * (x - CH_XI) / (CH_XO - CH_XI);
// bolts: down through the pod lid into the pod's own lid bosses (M3 x 30)
CH_BOLTS = [[176, -50], [176, 50]];
// buttons on the right cheek [x, z, kind]; the left cheek is drawn in the
// same (right-hand) frame and mirrored, so its "LEFT" is the outer one.
CH_BTN_R = [[130, 72, "sq"], [113, 40, "rd"], [146, 42, "rd"]];          // CIRCLE, VIEW, START
CH_BTN_L = [[130, 69, "sq"], [130, 31, "sq"], [149, 50, "sq"], [111, 50, "sq"]];   // UP, DOWN, LEFT, RIGHT
CH_DOTS  = [[106, 90], [152, 90], [106, 16], [150, 18]];                 // dummy bolt heads on the face

// joint posts [x, y, z0, z1] (link plates sit below them, screws from below).
// The cheek prints on its seam face, so its bosses that hang from the top
// wall are ribs along y (CH_RIBS: [x, y, z of the flat seat]), 45 deg below.
POSTS_BR = [[98, -113.4, 3.5, 13.5], [88, -20, 115, 139]];
POSTS_CH = [[110, -120.7, 3.5, 13.5]];
CH_RIBS  = [[106, -20, 115]];

NA_X0 = 222;                     // nacelle inner face: 5 mm outside the pivot cap

// ============================================================== primitives ==
module hp(pts) hull() for (p = pts) translate(p) cube(0.2, center = true);
module both() { children(); mirror([1, 0, 0]) children(); }
module bolt(d = 5.6, h = 1.4) cylinder(d1 = d, d2 = d - 1, h = h, $fn = 20);
module hexb(af = 5.5, h = 1.6) cylinder(d1 = af / cos(30), d2 = af / cos(30) - 0.8, h = h, $fn = 6);
// keep the half space n . p <= c  (n = unit (nx, ny), vertical planes only)
module keep_le(nx, ny, c) rotate([0, 0, atan2(ny, nx)]) translate([c - 3000, -1500, -100]) cube([3000, 3000, 600]);
// a (y, z) polygon as a thin slice in the plane x = 0
module yz(t = 0.01) rotate([90, 0, 90]) linear_extrude(t, center = true) children();
// the profile pushed 20 mm below the desk, so the hollow opens the bottom
function sunk(prof) = [for (p = prof) [p[0], p[1] <= 0 ? -20 : p[1]]];
module prof2d(prof, t) if (t == 0) polygon(prof); else offset(delta = -t) polygon(sunk(prof));
module band2d(prof, t) intersection() { prof2d(prof, t); translate([-500, -30]) square([1000, 31]); }
// diamond post: prints without support lying down or standing up
module post(p) translate([p[0], p[1], p[2]]) rotate([0, 0, 45]) translate([-4, -4, 0]) cube([8, 8, p[3] - p[2]]);
// rib along y hanging from a top wall: flat seat at z0; its inboard flank is
// flatter than 45 deg so it stays under 45 deg in the cheek's tilted print frame
module rib(x, y, z0, len = 12) translate([x, y + len / 2, z0]) rotate([90, 0, 0])
  linear_extrude(len) polygon([[-4, 0], [4, 0], [16, 12], [16, 40], [-20, 40], [-20, 12]]);
module on_cheek(x, z) translate([x, ch_y(z), z]) rotate([90 - CH_LEAN, 0, 0]) children();
module on_screen(x, z) translate([x, scr_y(z), z]) rotate([90 - SCREEN_LEAN, 0, 0]) children();

// ------------------------------------------------------------- outer forms --
module sweep_form(prof, w0, w1, t) hull() for (s = [-1, 1]) {
  translate([s * (w1 - t), 0, 0]) yz() prof2d(prof, t);
  translate([s * (w0 - t), 0, 0]) yz() band2d(prof, t);
}
module bridge_form(t = 0) {
  sweep_form(BR_PROF, BR_W0, BR_W1, t);
  sweep_form(BR_STRIP, BR_W0, BR_W0 - 4, t);
}
module cheek_form(t = 0) {                       // right cheek
  intersection() {
    hull() {
      translate([CH_XI, 0, 0]) yz() prof2d(ch_prof(CH_ZI, 18), t);
      translate([CH_XO - t, 0, 0]) yz() prof2d(ch_prof(CH_ZO, 6), t);
    }
    keep_le(1, -1, CH_CF / sqrt(2) - t);
    keep_le(1, 1, CH_CR / sqrt(2) - t);
  }
}
module outer() { bridge_form(); both() cheek_form(); }

module cavity() { bridge_form(WALL); both() cheek_form(WALL); }

// The cheek prints on its seam face (world +x = up), so the pockets that its
// outer end wall would close off - in front of and behind the pod's 45 deg
// corners, and the slot over the lid - are filled to a 45 deg cap instead.
module cheek_fills() {
  e = CH_XO - WALL;                                  // the end wall's inner face
  cf = CH_CF - WALL * sqrt(2);  cr = CH_CR - WALL * sqrt(2);
  pf = 245 + CLR * sqrt(2) + 1;                      // pod corners: x -+ y = 245 (+1 mm more at the corner)
  // front pocket: between x - y = cf and x - y = pf, capped by x + y = e + (e - cf)
  kf = 2 * e - cf;
  translate([0, 0, Z0]) linear_extrude(130) polygon([[186, kf - 186], [186, 186 - pf], [(kf + pf) / 2, (kf - pf) / 2]]);
  // rear pocket: between x + y = cr and x + y = pf, capped by x - y = e - (cr - e)
  kr = 2 * e - cr;
  translate([0, 0, Z0]) linear_extrude(130) polygon([[186, 186 - kr], [186, pf - 186], [(kr + pf) / 2, (pf - kr) / 2]]);
  // slot over the lid: capped by x + 1.2 z = e + 1.2 (100 + CLR) - 1.2, not
  // 1.0, so the cap is still <= 45 deg after the print frame's 4.9 deg tilt
  kz = e + 1.2 * (100 + CLR);
  translate([0, 120, 0]) rotate([90, 0, 0]) linear_extrude(240) polygon([[186, (kz - 186) / 1.2], [186, 140], [kz - 1.2 * 140, 140]]);
}

// everything of the mechanism the shell must stay clear of
module envelope() {
  both() translate([0, 0, -1]) linear_extrude(100 + CLR + 1) offset(r = CLR) polygon(body_pod_fp());
  // the afterburner gate housing outside each pod's outer wall, under the arm
  // (grown along the axes by CLR * sqrt 3, so its corners keep CLR too)
  both() hull() for (d = [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0], [0, 0, -1], [0, 0, 1]]) translate(d * CLR * sqrt(3)) gate_housing_solid();
  hull() {
    translate([0, 0, -1]) linear_extrude(47) offset(r = CLR) polygon(body_con_fp());
    translate([-79, 69, -1]) cube([158, 8, 92]);
  }
}
// the bridge's share of the shell: inside its side planes
module bridge_region() hull() for (s = [-1, 1], y = [-300, 300], z = [-10, 300]) translate([s * br_side(z), y, z]) cube(0.2, center = true);

// ------------------------------------------------------------- the shell --
// internal bosses and posts (added after hollowing; trimmed to the outer form)
module shell_bosses() {
  intersection() {
    outer();
    union() {
      for (p = concat(POSTS_BR, POSTS_CH)) both() post(p);
      for (r = CH_RIBS) both() rib(r[0], r[1], r[2]);
      for (h = ROOF_HOLES) translate([h[0], h[1], BR_H - 12]) cylinder(d = 9, h = 12);
      both() for (b = CH_BOLTS) rib(b[0], b[1], 100, 14);
      both() cheek_fills();
    }
  }
}

// holes and engraving, in place (side: which cheek is which)
module shell_cuts() {
  // the insert covers the window, so the face only opens for the OLED module
  // (a 38 mm bridge when it prints roof-down, not a 136 mm one)
  on_screen(0, SCR_Z) translate([OLED_OFF[0], OLED_OFF[1], 0]) cube([38, 36, 16], center = true);
  for (sx = [-1, 1], sz = [-1, 1]) on_screen(sx * BEZ_HOLES[0], SCR_Z + sz * BEZ_HOLES[1]) cylinder(d = m3_clear, h = 20, center = true);
  // ARM toggle (M6 bushing) and the ARMED LED on the strip's chamfer
  translate([0, -120, 16]) rotate([90, 0, 0]) cylinder(d = arm_bush_d, h = 12, center = true);
  translate([0, -114, 34]) rotate([45, 0, 0]) cylinder(d = led_d + 0.2, h = 12, center = true);
  // paint recesses for the blue lights (the knobs are glued on flat)
  for (sx = [-1, 1]) translate([sx * 46 - 9, -121, 10]) cube([18, 2, 8]);
  // USB cable out of the rear wall
  translate(USB) cube([26, 14, 20], center = true);
  // roof plate pilots
  for (h = ROOF_HOLES) translate([h[0], h[1], BR_H - 10]) cylinder(d = m3_pilot, h = 20);
  // joint post pilots, from below
  for (p = concat(POSTS_BR, POSTS_CH)) both() translate([p[0], p[1], p[2] - 1]) cylinder(d = m3_pilot, h = 9);
  for (r = CH_RIBS) both() translate([r[0], r[1], r[2] - 1]) cylinder(d = m3_pilot, h = 9);
  // cheek bolts: through, head sunk in the top
  both() for (b = CH_BOLTS) translate([b[0], b[1], 99]) {
    cylinder(d = m3_clear, h = 60);
    translate([0, 0, ch_top(b[0]) - 100 - 1.6]) cylinder(d = 6.2, h = 20);
  }
  // cheek buttons: right = Circle / View / Start, left = the D-pad
  for (b = CH_BTN_R) on_cheek(b[0], b[1]) cylinder(d = btn_d + 0.4, h = 20, center = true);
  mirror([1, 0, 0]) for (b = CH_BTN_L) on_cheek(b[0], b[1]) cylinder(d = btn_d + 0.4, h = 20, center = true);
  // yellow stripe grooves on each cheek top, and a panel line on the face
  both() {
    for (x = [158, 170]) translate([x - 0.5, -88, ch_top(x) - 0.8]) cube([1, 128, 10]);
    on_cheek(129, 53) translate([0, 0, -0.8]) linear_extrude(2) difference() {
      offset(r = 2) square([56, 82], center = true);
      offset(r = 1) square([54, 80], center = true);
    }
  }
}

module shell_solid() {
  difference() {
    intersection() {
      union() { difference() { outer(); cavity(); } shell_bosses(); }
      translate([-1000, -1000, Z0]) cube([2000, 2000, 1000]);
    }
    // the bolt ribs sit right on the lid (z 100), inside the clearance zone
    difference() { envelope(); both() for (b = CH_BOLTS) translate([b[0] - 20, b[1] - 8, 99.9]) cube([40, 16, 5]); }
    shell_cuts();
  }
}

// dummy bolt heads on the cheek faces (outside the hollowing, added last)
module cheek_dots() both() for (d = CH_DOTS) on_cheek(d[0], d[1]) bolt(5, 1.2);

module bridge() intersection() { shell_solid(); bridge_region(); }
module cheek_right() {
  difference() {
    union() { shell_solid(); cheek_dots(); }
    bridge_region();
    translate([-1000, -1000, -10]) cube([1000, 2000, 1000]);         // x < 0
  }
}
module cheek_left() mirror([1, 0, 0]) difference() {
  mirror([1, 0, 0]) union() { shell_solid(); cheek_dots(); }
  bridge_region();
  translate([-1000, -1000, -10]) cube([1000, 2000, 1000]);
}

// ================================================================ nacelle ==
module nacelle_form() {
  hp([[NA_X0, -112, 0], [272, -100, 0], [NA_X0, 84, 0], [266, 70, 0],
      [NA_X0, -104, 58], [NA_X0, -86, 80], [258, -84, 64], [252, -72, 74],
      [NA_X0, 60, 84], [254, 52, 66]]);
  hp([[266, -98, 0], [296, -76, 0], [262, 60, 0], [288, 44, 0],
      [264, -92, 34], [282, -74, 20], [262, 50, 32], [280, 40, 18]]);
}
// one rail under the arm on the pilot side (the afterburner gate housing fills
// the other side), beside the desk ear, magnets at the pod end
module nacelle_rails() for (s = [-1]) hp([[pod_x1 + 0.3, s * 26, 0], [NA_X0 + 2, s * 26, 0], [pod_x1 + 0.3, s * 62, 0], [NA_X0 + 2, s * 62, 0],
                                             [pod_x1 + 0.3, s * 28, 16], [NA_X0 + 2, s * 28, 20], [pod_x1 + 0.3, s * 58, 16], [NA_X0 + 2, s * 58, 20]]);
module nacelle() {
  difference() {
    union() {
      nacelle_form();
      nacelle_rails();
      // armour plate on the pilot-side facet
      translate([NA_X0 + 6, -108, 10]) rotate([90 - atan(8 / 58), 0, 0]) translate([0, 0, -0.5]) cube([36, 40, 2.5]);
    }
    for (m = shell_magnets) translate([pod_x1 - 1, m[0], m[1]]) rotate([0, 90, 0]) cylinder(d = mag_d[0] + 0.3, h = mag_d[1] + 1.5);   // from the air: hp() pads the rail face to pod_x1 + 0.2
    for (i = [0 : 3]) translate([262, -60 + i * 12, 30]) rotate([0, 20, 0]) cube([12, 3, 24], center = true);   // louvres
    // yellow stripe grooves and a paint recess for a blue light
    for (dy = [0, 9]) hull() {
      translate([NA_X0 + 4, -88 + dy, 79]) cube([1, 1, 4]);
      translate([NA_X0 + 30, -78 + dy, 72]) cube([1, 1, 4]);
    }
    translate([NA_X0 + 24, -110, 50]) rotate([90 - atan(8 / 58), 0, 0]) cylinder(d = 9, h = 3, center = true, $fn = 20);
    // rubber feet, as under the pods
    for (p = [[250, -70], [250, 50]]) translate([p[0], p[1], -1]) cylinder(d = 10.5, h = 2);
  }
}

// =============================================================== small parts ==
module roof_plate() {                            // flat, origin = its centre on the roof
  difference() {
    union() {
      linear_extrude(2.5) offset(r = 3) offset(delta = -3) square([148, 96], center = true);
      hull() {
        translate([0, 0, 2.5]) linear_extrude(0.01) square([128, 76], center = true);
        translate([0, 0, 4]) linear_extrude(0.01) square([125, 73], center = true);
      }
      for (p = [[-70, 0], [70, 0], [0, -44], [0, 44]]) translate([p[0], p[1], 2.5]) hexb(5, 1.4);
    }
    for (h = ROOF_HOLES) translate([h[0], h[1] + 22, -1]) { cylinder(d = m3_clear, h = 10); translate([0, 0, 3.3]) cylinder(d = 6, h = 5); }
    for (dy = [-6, 6]) translate([-60, dy - 0.5, 3.2]) cube([120, 1, 2]);     // stripe grooves
    for (i = [0 : 4]) translate([30 + i * 7, -30, 2.6]) cube([3.2, 22, 3]);    // vent slots
  }
}
ROOF_CENTRE = [0, -22, BR_H];

module bezel() difference() {
  linear_extrude(3) offset(r = 3) offset(delta = -3) square(BEZ, center = true);
  translate([0, 0, -1]) linear_extrude(5) square(WIN, center = true);
  for (sx = [-1, 1], sy = [-1, 1]) translate([sx * BEZ_HOLES[0], sy * BEZ_HOLES[1], -1]) cylinder(d = m3_clear, h = 5);
  translate([0, 0, 1.6]) linear_extrude(2) difference() { square([BEZ[0] - 5, BEZ[1] - 5], center = true); square([WIN[0] + 4, WIN[1] + 4], center = true); }
}

// The 1.3" OLED (SH1106/SSD1306 module, ~35 x 33 PCB, M2 holes ~30 x 28 -
// check yours) shows through a window; the rest is a dark HUD panel.
OLED_WIN = [30, 16];  OLED_HOLES = [30.4, 28];  OLED_OFF = [-38, 4];
module screen_insert() difference() {
  union() {
    linear_extrude(2) square([WIN[0] + 10, WIN[1] + 10], center = true);
    for (sx = [-1, 1], sy = [-1, 1]) translate([OLED_OFF[0] + sx * OLED_HOLES[0] / 2, OLED_OFF[1] + sy * OLED_HOLES[1] / 2, 2]) cylinder(d = 5, h = 4);
  }
  translate([OLED_OFF[0], OLED_OFF[1], 0]) cube([OLED_WIN[0], OLED_WIN[1], 10], center = true);
  for (sx = [-1, 1], sy = [-1, 1]) translate([OLED_OFF[0] + sx * OLED_HOLES[0] / 2, OLED_OFF[1] + sy * OLED_HOLES[1] / 2, 1]) cylinder(d = 1.8, h = 6);
  // HUD engraving on the face (it prints face down: 0.6 mm deep)
  translate([0, 0, -0.01]) linear_extrude(0.6) {
    for (i = [0 : 3]) translate([10, -18 + i * 12]) square([50 - i * 8, 1]);
    translate([24, 0]) difference() { circle(r = 16); circle(r = 15); }
    translate([24, 0]) square([1, 26], center = true);
    translate([24, 0]) square([26, 1], center = true);
  }
}

module guard() difference() {                   // flat, origin = the bushing hole; 2 mm base: panel 3 + guard 2 leaves 3 mm of the 8 mm bushing for the nut
  union() {
    translate([-17, -15, 0]) cube([34, 30, 2]);
    for (sx = [-1, 1]) hull() {
      translate([sx * 13 - 2, -14, 0]) cube([4, 28, 2]);
      translate([sx * 13 - 2, -8, 0]) cube([4, 14, 24]);
    }
  }
  translate([0, 0, -1]) cylinder(d = arm_bush_d, h = 5);
}
module surround_sq() difference() {
  hull() { translate([-9, -9, 0]) cube([18, 18, 0.01]); translate([-8, -8, 1.49]) cube([16, 16, 0.01]); }
  translate([0, 0, -1]) cylinder(d = btn_d + 0.4, h = 4);
}
module surround_rd() difference() {
  cylinder(d1 = 21, d2 = 19, h = 1.5);
  translate([0, 0, -1]) cylinder(d = btn_d + 0.4, h = 4);
}
module knob() { cylinder(d = 14 / cos(30), h = 5, $fn = 6); translate([0, 0, 5]) cylinder(d = 9, h = 3); }   // glued flat on the strip
module link() difference() {
  hull() { cylinder(d = 10, h = 3); translate([18, 0, 0]) cylinder(d = 10, h = 3); }
  translate([0, 0, -1]) cylinder(d = m3_clear, h = 5);
  hull() for (x = [13.5, 18.5]) translate([x, 0, -1]) cylinder(d = m3_clear, h = 5);
}

// ================================================================ preview ==
module toggle_preview(up) {
  color("Silver") rotate([90, 0, 0]) {
    translate([0, 0, 3]) cylinder(d = 9, h = 2, $fn = 6);
    cylinder(d = 6, h = 9, $fn = 24);
    translate([0, 0, 8]) rotate([up ? -22 : 22, 0, 0]) cylinder(d1 = 2.5, d2 = 3, h = 12, $fn = 16);
  }
}
module shell_preview() {
  color(SHELL) bridge();
  color(SHELL) cheek_right();
  color(SHELL) cheek_left();
  color(SHELL) both() nacelle();
  shell_details();
}
// the small coloured parts in place (light enough for the quick preview)
// e = 0 assembled .. 1 exploded (the pieces move as EXPLODE_* below)
EXPLODE_CHEEK = [70, 0, 30];  EXPLODE_NACELLE = [150, 0, 0];  EXPLODE_ROOF = [0, 0, 80];
// only = "all", or one colour group for the simulation's meshes:
//   roof, bezel, screen, red, orange, blue, dark (knobs + button caps), knobs, yellow, toggle
// and, split by the piece each is fixed to (for exploded views):
//   red_bridge, red_cheek_r, blue_bridge, blue_cheek_r, yellow_r, yellow_l
module shell_details(e = 0, only = "all") {
  function on(k) = only == "all" || only == k;
  if (on("roof"))   color(GREY) translate(ROOF_CENTRE + e * EXPLODE_ROOF) roof_plate();
  if (on("bezel"))  color("Silver") on_screen(0, SCR_Z) translate([0, 0, 2 + 60 * e]) bezel();
  if (on("screen")) color(DARK) on_screen(0, SCR_Z) translate([0, 0, 30 * e]) screen_insert();
  if (on("red") || on("red_bridge")) {
    color("Red") translate([0, -120 - 40 * e, 16]) rotate([90, 0, 0]) guard();
    color("Red") translate([0, -114, 34]) rotate([45, 0, 0]) cylinder(d = 5, h = 3, $fn = 16);
  }
  if (on("toggle")) translate([0, -123, 16]) toggle_preview(arm_up);
  for (sx = [-1, 1]) {
    if (on("dark") || on("knobs")) color(DARK) translate([sx * 76, -120, 16]) rotate([90, 0, 0]) knob();
    if (on("blue") || on("blue_bridge")) color("DeepSkyBlue") translate([sx * 46 - 9, -121.2, 10]) cube([18, 1, 8]);
  }
  translate(e * EXPLODE_CHEEK) for (b = CH_BTN_R) on_cheek(b[0], b[1]) {
    if (on(b[2] == "sq" ? "red" : "blue") || on(b[2] == "sq" ? "red_cheek_r" : "blue_cheek_r"))
      color(b[2] == "sq" ? "Red" : "DeepSkyBlue") translate([0, 0, 25 * e]) if (b[2] == "sq") surround_sq(); else surround_rd();
    if (on("dark")) color(DARK) translate([0, 0, 45 * e]) cylinder(d = btn_d, h = 4, $fn = 32);
  }
  mirror([1, 0, 0]) translate(e * EXPLODE_CHEEK) for (b = CH_BTN_L) on_cheek(b[0], b[1]) {
    if (on("orange")) color("Orange") translate([0, 0, 25 * e]) surround_sq();
    if (on("dark")) color(DARK) translate([0, 0, 45 * e]) cylinder(d = btn_d, h = 4, $fn = 32);
  }
  for (m = [0, 1]) if (on("yellow") || on(m == 0 ? "yellow_r" : "yellow_l"))
    color(YEL) mirror([m, 0, 0]) translate(e * EXPLODE_CHEEK) for (x = [158, 170]) translate([x - 0.4, -88, ch_top(x) - 0.7]) cube([0.8, 128, 0.8]);
}

// ============================================================ print parts ==
B = atan((BR_W0 - BR_W1) / BR_H);               // seam plane tilt
module print_cheek(m) {
  // seam face on the bed: the plane x = br_side(z) rotated onto z = 0
  translate([0, 0, -BR_W0 * cos(B)]) rotate([0, -90, 0]) rotate([0, B, 0]) if (m) mirror([1, 0, 0]) cheek_left(); else cheek_right();
}
if (part == "preview")     shell_preview();
// in assembly position, for the look renders and the clash checks
if (part == "asm_bridge")  bridge();
if (part == "asm_cheek_r") cheek_right();
if (part == "asm_cheek_l") cheek_left();
if (part == "asm_nacelle") both() nacelle();
if (part == "asm_nacelle_r") nacelle();
if (part == "bridge")      translate([0, 0, BR_H]) rotate([180, 0, 0]) bridge();
if (part == "cheek")       if (mirror_left) mirror([1, 0, 0]) print_cheek(true); else print_cheek(false);
if (part == "nacelle")     if (mirror_left) mirror([1, 0, 0]) nacelle(); else nacelle();
if (part == "roof_plate")  roof_plate();
if (part == "bezel")       bezel();
if (part == "screen")      screen_insert();          // face down, standoffs up
if (part == "guard")       guard();
if (part == "surround_sq") surround_sq();
if (part == "surround_rd") surround_rd();
if (part == "knob")        knob();
if (part == "link")        link();
