// PodWheel v0.4 - lever arm + pivot parts (right side; mirror for the left)
//
// Pivot stack on the M8 x 80 bolt (outside -> in):
//   bolt head (hex pocket in the arm) | arm | washer (or friction ring) |
//   608 in the outer wall | ring | crank | spacer | 608 in the bulkhead | washer | nyloc || coupler
// The bolt is locked to the arm, the nyloc clamps the stack, and the coupler sits over the
// nyloc (12-point pocket), so it all turns together on the bearings.
// The coupler only drives the sensor and carries the idle-click notch. The
// return springs act on a separate crank plate (spring.scad) and the hard
// stops are the drive pins in the outer wall, so no big load ever goes
// through the bolt thread or the coupler.
//
//   part = "arm" | "cap" | "coupler" | "spacer" | "ring" | "friction_ring" | "sensor_plate" | "all"
include <params.scad>

part = "all";
mirror_left = false;
sensor = lever_sensor;   // "pot" | "as5600" (export_stl.sh builds both couplers)

E = arm_elbow;  T = arm_top;
cap_d = 2 * arm_eye_r - 6;
wire_exit = wire_r * E / norm(E);   // where the wire leaves the arm (inner face); body.scad's arc slot uses the same wire_r

// arm outline in the YZ plane, relative to the pivot
module arm_lobe(i) {   // the outline is two convex lobes: eye-elbow, elbow-top
  if (i == 0) hull() { circle(r = arm_eye_r); translate(E) circle(r = arm_elbow_r); }
  else hull() {
    translate(E) circle(r = arm_elbow_r);
    translate([T[0] - arm_top_w/2, T[1] - 14]) square([arm_top_w, 14]);
  }
}
module arm_2d() { arm_lobe(0); arm_lobe(1); }

// 2D (x, y) -> world (Y, Z); extrusion -> world X
module yz() { rotate([90, 0, 90]) children(); }

// Afterburner cam on the eye, in the arm's own frame (angle from +Y).
// The roller sits at gate_phi; at lever angle a the arm point under it is at
// gate_phi + a, so the gate is at gate_phi + lever_gate.
cam_a0 = gate_phi - lever_back - 5;                  // relief starts (brake stop + margin)
cam_g  = gate_phi + lever_gate;                      // gate
cam_a1 = gate_phi + lever_fwd + 3;                   // past the front stop
function cam_r(a) =
  a < cam_g - gate_rise / 2 ? gate_relief :
  a < cam_g + gate_rise / 2 ? gate_relief + (gate_step - gate_relief) * (a - cam_g + gate_rise / 2) / gate_rise :
  gate_step + (gate_top - gate_step) * (a - cam_g - gate_rise / 2) / (cam_a1 - cam_g - gate_rise / 2);
module cam_2d() {
  polygon(concat([[0, 0]], [for (a = [cam_a0 : 0.5 : cam_a1]) cam_r(a) * [cos(a), sin(a)]]));
}
module cam_sector() {   // the part of the eye the cam replaces
  polygon(concat([[0, 0]], [for (a = [cam_a0 : 1 : cam_a1]) 40 * [cos(a), sin(a)]]));
}

module arm() {
  difference() {
    union() {
      // bevelled edges: a 45 deg chamfer on the inner face (it prints on the
      // bed, so a step there would hang in the air), a 1.5 mm step on the outer face;
      // the inner 11 mm of the eye carries the afterburner cam
      difference() {
        union() {
          translate([arm_x0 + 1.5, 0, piv_z]) yz() linear_extrude(arm_t - 3) arm_2d();
          translate([arm_x0, 0, piv_z]) yz() linear_extrude(arm_t) offset(-1.5) arm_2d();
          for (i = [0, 1]) hull() {
            translate([arm_x0, 0, piv_z]) yz() linear_extrude(0.01) offset(-1.5) arm_lobe(i);
            translate([arm_x0 + 1.5, 0, piv_z]) yz() linear_extrude(0.01) arm_lobe(i);
          }
        }
        translate([arm_x0 - 1, 0, piv_z]) yz() linear_extrude(gate_cam_w + 1) difference() { cam_sector(); circle(r = 25); }
      }
      translate([arm_x0, 0, piv_z]) yz() linear_extrude(gate_cam_w) difference() { cam_2d(); circle(r = 24); }
      // rivets along the rim of the outer face (skin: printed facing up, 0.8 mm domes)
      for (p = arm_rivets()) translate([arm_x0 + arm_t - 0.01, p[0], piv_z + p[1]]) scale([0.5, 1, 1]) sphere(d = 3.4, $fn = 16);
      // peg for the grip head; flats flush with the arm faces (the 20 mm peg
      // is wider than the 18 mm arm), so the arm still prints flat on its face
      intersection() {
        translate([arm_cx, T[0], piv_z + T[1]]) cylinder(d = peg_d, h = peg_len);
        translate([arm_x0, T[0] - peg_d, piv_z + T[1] - 1]) cube([arm_t, 2 * peg_d, peg_len + 2]);
      }
    }
    // recessed panel on the outer face only: the inner face prints on the bed,
    // where a recess would be a large unsupported bridge
    for (x = [arm_x0 + arm_t - 1.2])
      translate([x, 0, piv_z]) yz() linear_extrude(2.2) difference() {
        offset(-7) arm_2d();
        circle(r = arm_eye_r + 2);
      }
    // pivot bolt, hex head pocket, cap recess (outer face)
    translate([arm_x0 - 1, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = bolt_d + bolt_fit, h = arm_t + 2);
    translate([arm_x0 + arm_t - 5.5, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = (m8_head_af + m8_head_fit) / cos(30), h = 6, $fn = 6);
    translate([arm_x0 + arm_t - 2, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = cap_d + 0.4, h = 3);
    // wire channel: peg -> elbow -> exit on the inner face. Straight up the peg's
    // centre: the jog round the M4 cross bolt went with the bolt (v0.7, 2026-10-21).
    translate([arm_cx, T[0], piv_z + T[1] - 12]) cylinder(d = 8, h = peg_len + 13);
    chan([[T[0], T[1] - 12], E, wire_exit]);
    translate([arm_x0 - 1, wire_exit[0], piv_z + wire_exit[1]]) rotate([0, 90, 0]) cylinder(d = 7, h = arm_t/2 + 1);
    // M4 drive pins to the crank plate (heads hide under the cap)
    for (d = drive_angles) translate([arm_x0 - 1, drive_r * cos(d), piv_z + drive_r * sin(d)]) rotate([0, 90, 0]) {
      cylinder(d = m4_clear, h = arm_t + 2);
      translate([0, 0, arm_t + 1 - 5]) cylinder(d = 7.6, h = 6);
    }
    // grip head v0.7: 2 x M3 x 12 pilots in the front and back edges, 7 below the top, down
    // to 6.5 from the centre (2.5 mm off the wire channel). Replaces the M4 cross bolt.
    for (s = [-1, 1]) translate([arm_cx, T[0] + s * 25, piv_z + T[1] - 7]) rotate([s * 90, 0, 0])
      cylinder(d = m3_pilot, h = 25 - 6.5);
  }
}

module chan(pts) {
  for (i = [0 : len(pts) - 2]) hull() for (p = [pts[i], pts[i + 1]])
    translate([arm_cx, p[0], piv_z + p[1]]) sphere(d = 6.5, $fn = 24);
}

// decorative pivot cap, glued into the recess over the bolt head
// Rivet spots: 3.5 mm in from the edge of the arm, on the band between the
// edge and the recessed panels. [y, z] from the pivot.
function arm_rivets() = let(E = arm_elbow, n1 = [E[1], -E[0]] / norm(E), T = [arm_top[0], arm_top[1] - 7],
                            d2 = T - E, n2 = [d2[1], -d2[0]] / norm(d2))
  concat([for (t = [0.45, 0.62, 0.8], s = [-1, 1]) E * t + n1 * s * (arm_eye_r + (arm_elbow_r - arm_eye_r) * t - 3.5)],
         [for (t = [0.35, 0.7], s = [-1, 1]) E + d2 * t + n2 * s * (arm_elbow_r - 3.5)]);

// Pivot hub cap (skin): sits 2 mm deep in the recess on the arm's outer face and
// steps out like a turbine hub - flange, ring of bolt heads, hub, nut. Glued.
// Prints flat on its base; the flange rises at 45 deg, so no supports.
module cap() {
  difference() {
    union() {
      cylinder(d = cap_d, h = 2);
      translate([0, 0, 2]) cylinder(d1 = cap_d, d2 = cap_d + 8, h = 4);
      translate([0, 0, 6]) cylinder(d = cap_d - 6, h = 2.5);
      for (a = [0 : 30 : 359]) rotate([0, 0, a]) translate([(cap_d + 8) / 2 - 2.8, 0, 6]) cylinder(d = 4.6, h = 1.4, $fn = 6);
      translate([0, 0, 8.5]) cylinder(d1 = 32, d2 = 28, h = 2.5);
      translate([0, 0, 11]) cylinder(d = 14 / cos(30), h = 3.5, $fn = 6);
    }
    for (a = [0 : 45 : 359]) rotate([0, 0, a + 22.5]) translate([12, 0, 10.6]) cube([6, 1.6, 2], center = true);
    translate([0, 0, 12.5]) cylinder(d = 8, h = 3);
    // clearance for the M8 head: it stands 1.3-1.8 mm above the recess floor
    translate([0, 0, -1]) cylinder(d = m8_head_af / cos(30) + 1.5, h = 1 + 2.5);
    // ... and for the drive pin heads (1 mm above it): a ring, so it glues on at any angle
    translate([0, 0, -1]) difference() { cylinder(r = drive_r + 4.3, h = 1 + 2); cylinder(r = drive_r - 4.3, h = 3); }
  }
}

// coupler: slides on over the bolt's thread and the tightened nyloc (12-point pocket: the nut
// fits every 30 deg), the pot shaft (or magnet) in the other end. It carries the idle-click
// notch and drives the sensor, nothing else; it clamps nothing. To set the notch at idle, take
// the pot out of its wall, pull the coupler off, tighten the nyloc up to 30 deg more, refit.
module coupler() {
  // pot: the hub starts 1 mm past the end of the pot's bushing
  c0 = sensor == "as5600" ? coupler_x0 : potw_x + pot_bushing_len + 1;
  d0 = coupler_disc_x0;
  bolt_tip = arm_x0 + arm_t - 5.5 - bolt_len;
  difference() {
    union() {
      // hex: hold it while the pot grub goes in
      translate([c0, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = coupler_grip_af / cos(30), h = d0 - c0 + 0.01, $fn = 6);
      translate([d0, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = coupler_disc_d, h = coupler_x1 - d0);
      // nyloc cap: 45 deg cone down from the disc
      translate([coupler_x1 - 0.01, 0, piv_z]) rotate([0, 90, 0])
        cylinder(d1 = coupler_disc_d, d2 = coupler_cap_d, h = coupler_cap_x1 - coupler_x1 + 0.01);
    }
    // 12-point pocket over the nyloc (13 AF + 0.3), from 0.5 before the nut to the cap end
    for (r = [0, 30]) translate([coupler_nut_x - 0.5, 0, piv_z]) rotate([r, 0, 0]) rotate([0, 90, 0])
      cylinder(d = (m8_nut_af + 0.3) / cos(30), h = coupler_cap_x1 - coupler_nut_x + 1.5, $fn = 6);
    // 45 deg roof from the pocket down to the bolt bore: the pocket prints cap down, no flat bridge
    pr = (m8_nut_af + 0.3) / cos(30) / 2;
    translate([coupler_nut_x - 0.5 - (pr - (bolt_d + bolt_fit) / 2), 0, piv_z]) rotate([0, 90, 0])
      cylinder(r1 = (bolt_d + bolt_fit) / 2, r2 = pr, h = pr - (bolt_d + bolt_fit) / 2 + 0.01);
    // bolt bore through the disc, from 3 mm short of the bolt's tip (pot: straight on from the
    // shaft socket; a 0.1 mm floor between the two would print as a loose skin)
    bore_x0 = sensor == "as5600" ? bolt_tip - 3 : c0 + pot_shaft_len - pot_bushing_len - 0.01;
    translate([bore_x0, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = bolt_d + bolt_fit, h = coupler_x1 + 1 - bore_x0);
    if (sensor == "as5600") {
      // diametric magnet, pressed (and glued) flush into the end face
      translate([c0 - 1, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = magnet_d + 0.15, h = magnet_h + 1);
    } else {
      // pot shaft socket + M3 x 3 grub screw, sunk so its tip just reaches the shaft
      engage = pot_shaft_len - pot_bushing_len - 1;
      translate([c0 - 1, 0, piv_z]) rotate([0, 90, 0]) cylinder(d = pot_shaft_d + pot_shaft_fit, h = engage + 2);
      translate([c0 + engage / 2, 0, piv_z]) rotate([-90, 0, 0]) {
        cylinder(d = m3_pilot, h = 7);
        translate([0, 0, 6]) cylinder(d = 5, h = 6);
      }
    }
    // idle click: V-notch at the bottom of the rim for the spring-loaded roller
    translate([(d0 + coupler_x1)/2, 0, piv_z - coupler_disc_d/2]) rotate([45, 0, 0]) cube([coupler_x1 - d0 + 2, click_notch, click_notch], center = true);
  }
}

// Friction mode: replaces the M8 washer between the arm and the outer wall.
// Print in TPU. Rubs on the wall around the bearing, never on the bearing itself.
module friction_ring() {
  difference() {
    cylinder(d = friction_ring[1], h = friction_ring[2]);
    translate([0, 0, -1]) cylinder(d = friction_ring[0], h = friction_ring[2] + 2);
  }
}

// AS5600 carrier: screws to the pot wall in place of the pot (before the
// coupler goes on). The board drops into the pocket chip-side towards the
// coupler; a dot of hot glue holds it. Wires go out through the pot hole.
sp_x0 = potw_x + 3;                                         // pot wall face
sp_x1 = coupler_x0 - as5600_gap - 1.5;                     // board front: chip (~1.5 mm) + gap short of the magnet
module sensor_plate() {                                     // in pod coordinates
  w = 2 * sensor_plate_screw_y + 12;  h = as5600_pcb[1] + 10;
  difference() {
    translate([sp_x0, -w/2, piv_z - h/2]) cube([sp_x1 - sp_x0, w, h]);
    // board pocket + window behind it for the parts / pins on the back
    translate([sp_x1 - as5600_pcb[2] - 0.1, -as5600_pcb[0]/2 - 0.2, piv_z - as5600_pcb[1]/2 - 0.2])
      cube([5, as5600_pcb[0] + 0.4, as5600_pcb[1] + 0.4]);
    translate([sp_x0 - 1, -as5600_pcb[0]/2 + 2.5, piv_z - as5600_pcb[1]/2 + 2.5])
      cube([sp_x1 - sp_x0, as5600_pcb[0] - 5, as5600_pcb[1] - 5]);
    // fingernail notch to lift the board out
    translate([sp_x1 - 1.5, -4, piv_z + as5600_pcb[1]/2 - 1]) cube([3, 8, 4]);
    // 2 x M3 into the pot wall, heads on the coupler side
    for (sy = [-1, 1]) translate([sp_x0 - 1, sy * sensor_plate_screw_y, piv_z]) rotate([0, 90, 0]) {
      cylinder(d = m3_clear, h = 20);
      translate([0, 0, sp_x1 - sp_x0 - 1.8]) cylinder(d = 6, h = 5);
    }
  }
}

module spacer() {               // z 0 on bearing 2's inner race (12 mm: only the inner race), flange on the crank
  difference() {
    union() {
      cylinder(d = 12, h = spacer_len);
      translate([0, 0, spacer_len - spacer_flange[1]]) cylinder(d = spacer_flange[0], h = spacer_flange[1]);
    }
    translate([0, 0, -1]) cylinder(d = bolt_d + 0.4, h = spacer_len + 2);
  }
}
module ring() {                 // z 0 on the crank, z ring_len on bearing 1's inner race, in the outer wall's hole
  difference() {
    union() { cylinder(d = ring_d, h = ring_len - 0.5); cylinder(d = 12, h = ring_len); }
    translate([0, 0, -1]) cylinder(d = bolt_d + 0.4, h = ring_len + 2);
  }
}

// ------------------------------------------------------------ preview ------
module arm_preview(angle = 0) {
  translate([0, 0, piv_z]) rotate([-angle, 0, 0]) translate([0, 0, -piv_z]) {
    color("Tan") arm();
    color("Silver") translate([arm_x0 + arm_t - 2, 0, piv_z]) rotate([0, 90, 0]) cap();
    color("OrangeRed") coupler();
  }
}

module place() { if (mirror_left) mirror([1, 0, 0]) children(); else children(); }

if (part == "arm")     place() rotate([0, -90, 0]) translate([-arm_x0, 0, 0]) arm();   // flat on the bed
if (part == "cap")     cap();
if (part == "coupler") place() rotate([0, 90, 0]) translate([-coupler_cap_x1, 0, -piv_z]) coupler();  // nyloc cap down
if (part == "spacer")  translate([0, 0, spacer_len]) mirror([0, 0, 1]) spacer();   // flange down
if (part == "ring")    ring();
if (part == "friction_ring") friction_ring();
if (part == "sensor_plate")  rotate([0, -90, 0]) translate([-sp_x0, 0, -piv_z]) sensor_plate();  // pot-wall face down
if (part == "all")     arm_preview(20);
