// PodWheel v0.4 - lever return-to-idle mechanism (right pod; mirror for the left)
//
//            pilot side (-Y)                         front (+Y)
//   [M5 preload]-[seat]-[THRUST spring]-[piston]==neck==[head] (roller) [head]==[piston]-[BRAKE spring]-[seat]-[M5]
//
// The 623 roller sits on the crank plate, 20 mm below the pivot. Pushing the
// lever forward swings the roller back (-Y) into the thrust plunger; pulling it
// back swings the roller forward into the brake plunger. Each plunger is held
// by an M3 peg in a slot, so at idle both springs are pre-loaded but neither
// touches the roller: leaving idle needs a small break-out force (you feel it),
// and the lever always comes back to the same spot.
//
//   part = "crank" | "plunger_thrust" | "plunger_brake" | "seat" | "click" | "click_seat" | "all"
include <params.scad>

part = "all";
mirror_left = false;

// ------------------------------------------------- shared tube layout -------
// u = distance from the pivot plane along the tube (|y|); s = -1 thrust, +1 brake
function spec(s) = s < 0 ? thrust_spring : brake_spring;
function u_head(s)   = face_gap;                          // plunger face at idle
function u_piston(s) = face_gap + 3 + spec(s)[0];         // piston start at idle
// the tube starts 1 mm before the piston, or further out if the plunger head would reach it at
// full travel: the thrust head hit the mouth at 48.6 deg, before the 50 deg pin stop (2026-10-22)
function u_mouth(s)  = max(u_piston(s) - 1, u_head(s) + spec(s)[2] + 3 + 0.6);
function u_spring(s) = u_piston(s) + piston_len;
function preload(s)  = s < 0 ? thrust_preload : brake_preload;
function u_seat(s)   = u_spring(s) + spec(s)[1] - preload(s);
function u_cap(s)    = u_seat(s) + 3;                     // inner face of the end cap
function u_end(s)    = u_cap(s) + 6;
function u_peg(s)    = u_piston(s) + piston_len / 2;

// place a part drawn along +u (local X) onto the side s of the pod
module on_side(s) {
  translate([tube_x, 0, tube_z]) rotate([0, 0, s < 0 ? -90 : 90]) children();
}

// to = where the tube ends: the pod passes its outer face, so the tube runs
// into the wall and the preload nut has solid material behind it
module tube_solid(s, to = 0) {   // added to the pod
  e = max(to, u_end(s));
  on_side(s) hull() {
    translate([u_mouth(s), 0, 0]) rotate([0, 90, 0]) cylinder(d = tube_bore + 2 * tube_wall, h = e - u_mouth(s));
    translate([u_mouth(s), -(tube_bore/2 + tube_wall), -tube_z]) cube([e - u_mouth(s), tube_bore + 2 * tube_wall, 1]);
  }
}

module tube_cut(s) {             // subtracted from the pod
  on_side(s) {
    // bore: teardrop with a 45-degree roof (cut flat 1 mm above the circle) so the
    // top doesn't sag into the piston's 0.2 mm clearance when printed on its side
    translate([u_mouth(s) - 1, 0, 0]) rotate([90, 0, 90]) linear_extrude(u_cap(s) - u_mouth(s) + 1)
      intersection() {
        hull() { circle(d = tube_bore, $fn = 48); translate([0, tube_bore / 2 * sqrt(2)]) square(0.01, center = true); }
        translate([-tube_bore, -tube_bore]) square([2 * tube_bore, tube_bore * 1.5 + 1]);
      }
    // peg slot on top: inner end = idle stop
    hull() for (u = [u_peg(s) + 0.3, u_peg(s) + spec(s)[2] + 1])
      translate([u, 0, 0]) cylinder(d = 3.6, h = 20);
    // M5 preload screw, in from outside the pod. The spring pushes the screw
    // outwards, so the nut sits in a trap with solid material outboard of it;
    // drop it in from above through the slot (corner down: the hex holds it)
    translate([u_cap(s) - 1, 0, 0]) rotate([0, 90, 0]) cylinder(d = m5_clear, h = 40);
    translate([u_cap(s) + 1.5, 0, 0]) rotate([0, 90, 0]) cylinder(d = m5_nut_af / cos(30), h = m5_nut_h + 0.2, $fn = 6);
    translate([u_cap(s) + 1.5, -m5_nut_af / 2, 0]) cube([m5_nut_h + 0.2, m5_nut_af, 20]);
  }
}

// ------------------------------------------------------------- parts --------
// v = 7: one d 10.4 cylinder from head to tail + root fillet (2026-10-31, params plunger_neck_d);
// v = 6: the d 6 neck that snapped at the head (kept only for the before/after viewer, docs/plunger)
module plunger(s, v = 7) {       // drawn along +u, face at u = 0
  n = spec(s)[0];
  nd = v >= 7 ? plunger_neck_d : 6;
  pd = tube_bore - 0.6;
  difference() {
    union() {
      translate([0, -7, -6]) cube([3, 14, 18]);                        // head
      translate([2, 0, 0]) rotate([0, 90, 0]) cylinder(d = nd, h = n + 2); // neck
      // root fillet against the head: concave, wider at the bed, so it prints with no overhang
      if (v >= 7) translate([3, 0, 0]) rotate([0, 90, 0]) rotate_extrude($fn = 64) difference() {
        translate([nd / 2 - 0.01, 0]) square([plunger_fillet + 0.01, plunger_fillet]);
        translate([nd / 2 + plunger_fillet, plunger_fillet]) circle(r = plunger_fillet, $fn = 48);
      }
      translate([3 + n, 0, 0]) rotate([0, 90, 0]) cylinder(d = pd, h = piston_len);
      // 45-degree cone under the piston (v0.6 only): printed upright, a flat ledge would droop and flare
      if (nd < pd) translate([3 + n - (pd - nd) / 2, 0, 0]) rotate([0, 90, 0]) cylinder(d1 = nd, d2 = pd, h = (pd - nd) / 2 + 0.01);
    }
    // M3 peg, from above through the slot. The hole stopped at the axis, so the screw bottomed
    // before its head reached the tube and split the brake piston (2026-10-22): it now runs on to
    // 1.7 mm above the bottom, and the peg is turned in to the tube, then one turn back
    translate([3 + n + piston_len / 2, 0, -(tube_bore - 0.6) / 2 + 1.7]) cylinder(d = m3_pilot + 0.1, h = 20);
    // T / B on the back of the head: the two plungers look alike (2026-10-22)
    // (2026-10-31: up to z 9.3, size 4, so the recess stays clear of the d 10.4 body's fillet)
    translate([3.01, 0, v >= 7 ? 9.3 : 7.5]) rotate([90, 0, -90]) linear_extrude(0.61)
      text(s < 0 ? "T" : "B", size = v >= 7 ? 4 : 5, font = "Liberation Sans:style=Bold", halign = "center", valign = "center");
  }
}

module seat(t = 3) {
  difference() {
    cylinder(d = tube_bore - 0.6, h = t);
    translate([0, 0, -0.01]) cylinder(d1 = 5.5, d2 = 0, h = min(2.2, t - 0.6));   // centres the M5 tip
  }
}

module crank() {                 // in pod coordinates
  pts = [for (a = drive_angles) drive_r * [cos(a), sin(a)]];
  difference() {
    union() {
      translate([crank_x0, 0, piv_z]) rotate([90, 0, 90]) linear_extrude(crank_t) hull() {
        circle(r = 14);
        for (p = pts) translate(p) circle(r = 7);
        translate([0, -roller_r]) circle(r = 8);
      }
      // collar out to the roller; its last 0.5 mm is a 5 mm boss that touches
      // only the 623's inner ring (a full face would brake the outer ring).
      // The left crank's 8 mm collar snapped off at the plate under the thrust plunger (2026-10-29):
      // 9.2 mm (still 0.4 inside the roller, so it never touches a plunger face), then a cone from
      // just past the plunger heads (x tube_x + 7) into the plate, so the root has no sharp corner.
      translate([tube_x + roller_w/2 + 0.7, 0, tube_z]) rotate([0, 90, 0]) cylinder(d = crank_collar_d, h = crank_x0 - tube_x - roller_w/2 - 0.5);
      translate([tube_x + 7.6, 0, tube_z]) rotate([0, 90, 0])
        cylinder(d1 = crank_collar_d, d2 = crank_root_d, h = crank_x0 - tube_x - 7.6 + 0.01);
      translate([tube_x + roller_w/2 + 0.2, 0, tube_z]) rotate([0, 90, 0]) cylinder(d = 5, h = 0.51);
    }
    translate([crank_x0 - 1, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = crank_hole, h = crank_t + 2);   // on the bolt
    // drive pins: plain holes, a snug slide (no thread, no nut: the bolt stack sets the plate)
    for (p = pts) translate([crank_x0 - 1, p[0], piv_z + p[1]]) rotate([0, 90, 0]) cylinder(d = crank_pin_hole, h = crank_t + 2);
    // roller axle: M3 x 16 from the roller side, threaded into collar + plate (11.8 mm).
    // Nothing on the plate's outer face: it runs 0.5 mm from the outer wall.
    translate([tube_x - 10, 0, tube_z]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = crank_x0 + crank_t - 1 - tube_x + 10);
  }
}

// idle click: a 623 roller pressed into the V-notch at the bottom of the coupler disc
module click() {                 // local: base at z = 0, roller axis along X at z = 13
  difference() {
    union() {
      translate([-6, -8, 0]) cube([12, 16, 9]);
      for (sx = [-1, 1]) translate([sx * (roller_w/2 + 0.3 + 1.6) - 1.6, -4, 0]) cube([3.2, 8, 16]);
    }
    translate([0, 0, -0.01]) cylinder(d = 9.0, h = 6);                     // spring pocket (D11742 is 8.3 OD)
    // roller gap: its floor sits 0.5 below the roller, so the 623 centres on the axle hole.
    // It was the base top (z = 9), 1 mm too high: the axle couldn't reach the bearing (2026-10-20)
    translate([-(roller_w/2 + 0.3), -8, 13 - roller_d/2 - 0.5]) cube([roller_w + 0.6, 16, 10]);
    // axle: M3 x 10 socket screw threaded through both cheeks (no nut). Idle click:
    // head on the -X side (towards the pot); gate: head on the +X side, in the housing's slot
    translate([-10, 0, 13]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = 20);
  }
}
// v0.7 plunger for the idle click and the gate: two legs down the bore so it can't tip (click_leg)
module click_legs() {
  click();
  for (sy = [-1, 1]) translate([-6, sy > 0 ? click_leg_gap / 2 : -8, -click_leg]) cube([12, 8 - click_leg_gap / 2, click_leg + 0.01]);
}
module click_seat() { seat(); }

// Thrust preload stop (2026-10-29): a sleeve under the M5 x 25 head. Screwed in past the design
// preload, the thrust spring goes solid before the 50 deg pin stop and the hand's force lands on the
// crank's roller collar (the left one snapped). The sleeve lets the screw go in at most
// preload_extra_max past the design (tip on the seat), which keeps the spring above its 13.5 mm Ln.
preload_extra_max = 1.5;
thrust_screw_l = 25;
function preload_stop_len() = u_cap(-1) + thrust_screw_l - pod_y / 2 - preload_extra_max;   // 10.1
module preload_stop() {
  difference() {
    cylinder(d = 10, h = preload_stop_len());
    translate([0, 0, -0.01]) cylinder(d = m5_clear, h = preload_stop_len() + 0.02);
  }
}

// ------------------------------------------------------------ preview -------
module spring_preview(angle = 0) {
  translate([0, 0, piv_z]) rotate([-angle, 0, 0]) translate([0, 0, -piv_z]) {
    color("OrangeRed") crank();
    color("Silver") translate([tube_x - roller_w/2, 0, tube_z]) rotate([0, 90, 0]) cylinder(d = roller_d, h = roller_w);
  }
  for (s = [-1, 1]) {
    push = max(0, s < 0 ? roller_r * sin(angle) : roller_r * sin(-angle));
    color("Gold") on_side(s) translate([u_head(s) + push, 0, 0]) plunger(s);
    color(s < 0 ? "LightGreen" : "Tomato") on_side(s) translate([u_spring(s) + push, 0, 0]) rotate([0, 90, 0])
      cylinder(d = 10, h = u_seat(s) - u_spring(s) - push);
  }
}

module place() { if (mirror_left) mirror([1, 0, 0]) children(); else children(); }

if (part == "crank")          place() rotate([0, 90, 0]) translate([-crank_x0 - crank_t, 0, -piv_z]) crank();
if (part == "plunger_thrust") rotate([0, -90, 0]) plunger(-1);   // standing on its head: round piston, no support
if (part == "plunger_brake")  rotate([0, -90, 0]) plunger(1);
if (part == "seat")           seat();
if (part == "seat_thrust")    seat(thrust_seat_t);   // 2026-12-12: thinner, sets the thrust preload with the measured spring
if (part == "seat_gate")      seat(gate_seat_t);     // 2026-12-12: thicker, sets the gate preload with the measured spring
if (part == "click")          click();
if (part == "click_legs")     translate([0, 0, click_leg]) click_legs();   // legs on the bed
if (part == "click_seat")     click_seat();
if (part == "preload_stop")   preload_stop();
if (part == "all")            spring_preview(30);
