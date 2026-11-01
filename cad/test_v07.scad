// PodWheel - validation plate for the 2026-10-19..21 fixes (~2 h, PETG)
// Every piece is cut out of the real part's module, in the real part's print
// orientation, so it tests exactly what the long print will be.
//
//   axle    grip v0.7 axle tip: pot slot, retainer pilots       (LESSONS 5i)
//           -> fit the pot: board in the slot, retainer + M7 nut on, then slide the ring over
//   ring    grip bore (axle_od + 0.6): board and soldered pins must stay inside it
//   neck    grip v0.7 neck socket + 2 x M3 x 12 neck screws     (new, no cross bolt)
//           -> slide it onto the printed right arm, drill the arm's 2 pilots through it
//   trigger 4 mm front panel, 16 mm button hole lying on its side, nut room
//   gate    gate housing, open inner end, M3 x 16 stop pins, M4 nut slot, axle-head slot (5f, 5c)
//           -> a plate-13 click plunger + 623 + M3 x 10 axle slides in, pins thread in, nut drops in
//   crank   M4 drive pin pilots at 3.7 (left crank)                         (LESSONS 4)
//
//   part = "axle" | "ring" | "neck" | "trigger" | "gate" | "crank"
include <params.scad>
use <grip.scad>
use <body.scad>
use <spring.scad>

part = "axle";

// head frame -> print frame (x up, like grip.scad's "head"), base at z = 0
module head_up(x0) rotate([0, -90, 0]) translate([-x0, 0, 0]) children();

if (part == "axle")    // same as grip.scad part = "axle_test"
  translate([0, 0, -(head_x1 + axle_len - 22)]) rotate([0, -90, 0]) translate([0, 0, -grip_z])
    intersection() { head(); translate([head_x1 + axle_len - 22, -50, grip_z - 50]) cube([30, 100, 100]); }

if (part == "ring")
  difference() { cylinder(d = axle_od + 0.6 + 6, h = 16); translate([0, 0, -1]) cylinder(d = axle_od + 0.6, h = 18); }

if (part == "neck")    // x -13..14: the socket walls and the neck screws (z = -7), 30 mm of neck
  head_up(-13) intersection() { head(); translate([-13, -50, -30]) cube([27, 100, 38]); }

if (part == "trigger") // the front wall around the trigger hole
  head_up(-17) intersection() { head(); translate([-17, 17, grip_z - 13]) cube([26, 10, 26]); }

if (part == "gate")    // pod frame, standing like the pod: 7 mm of outer wall + the housing and gusset
  translate([0, 0, -10]) intersection() { pod(); translate([178, 20, 10]) cube([25, 48, 46]); }

if (part == "crank")   // one drive pin pilot with the plate around it, lying like the crank
  rotate([0, 90, 0]) translate([-crank_x0 - crank_t, 0, -piv_z])
    intersection() { crank(); translate([crank_x0 - 1, 15.56 - 7, piv_z - 15.56 - 7]) cube([crank_t + 2, 14, 14]); }
