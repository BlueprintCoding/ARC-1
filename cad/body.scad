// PodWheel v0.4 - body: two side pods (pivot + sensor) and the centre console
// The three bodies bolt together side by side (3 x M4 per joint).
// Each pod and the console has a separate flat-printed top.
//
//   part = "pod" | "pod_lid" | "console" | "panel" | "arm_base" | "arm_hood" | "all"
include <params.scad>
use <spring.scad>

part = "all";
mirror_left = false;
label_font = "Liberation Sans:style=Bold";

// ------------------------------------------------------------------ pod ----
pod_fp  = [[pod_x0, -85], [160, -85], [pod_x1, -60], [pod_x1, 60], [160, 85], [pod_x0, 85]];
pod_top = [[pod_x0, -64], [150, -64], [pod_x1 - 13, -44], [pod_x1 - 13, 44], [150, 64], [pod_x0, 64]];
joint_holes = [[-45, 18], [45, 18], [45, 60]];   // [y, z] on the pod / console interface
joint_wire  = [10, 30];
lid_bosses  = [[88, -75], [88, 75], [176, -50], [176, 50]];
// 2026-10-26: the lid screws went into d9 columns standing 88 mm from the floor, threaded in the PETG
// (what snapped in the console, LESSONS 5w). Now a short block hangs on a wall under each screw, a
// 45 deg gusset below it (no support), a captive M3 nut slid in from inside. Same holes: the lid
// doesn't change. The outboard pair hang on the outer wall; the console-side pair sit in the front
// and back corners, which stay full height in the body (the lid's walls are notched there).
lid_blk_depth = 10;     // under the lid
lid_blk_half  = 6;      // from the screw to the block's free sides
lid_nut_cover = 3;      // block above the nut
lid_corner    = [96, 66];   // the body keeps the console-side corners full height: x < 96, |y| > 66
wire_dir = arm_elbow / norm(arm_elbow);   // wire_r in params.scad, shared with arm.scad

module pod_shape() {
  hull() {
    linear_extrude(pod_lid_z) polygon(pod_fp);
    translate([0, 0, pod_h - 0.01]) linear_extrude(0.01) polygon(pod_top);
  }
}

module px(x0, x1) { translate([x0, 0, piv_z]) rotate([0, 90, 0]) children(); }  // helper: along X at the pivot

// Afterburner gate insert (v0.7): a separate block screwed to the outer wall, below
// the arm. Local frame (at_gate): +Y points away from the pivot along gate_phi, X stays X.
// The plunger is the idle-click plunger (spring.scad click()), roller first, then the
// D12098E spring, a seat, and an M4 x 12 preload screw from the outer end: fully in =
// the designed preload. The roller axle (M3 x 10, head on the +X side) runs in a slot
// along the +X side. Two M3 x 16 stop pins cross the bore; the plunger base rests on them.
// It was part of the pod: the pin holes cracked in 1.55 / 1.9 mm walls and the axle-head
// slot's roof met the upper pin (plate 16, 2026-10-21). Now 4.2 mm round each pin, the
// slot is straight (printed standing on its outer end, the bore is vertical), and a bad
// print costs a 40 min insert instead of the pod.
gate_x  = arm_x0 + 1.5 + (gate_cam_w - 1.5) / 2;     // roller centre line
gp_base = gate_r_stop + 18;                           // plunger base face (roller tip is 18 from it)
gp_seat = gp_base - 6 + gate_spring[0] - gate_spring[1];   // spring pocket is 6 deep
gp_end  = gp_seat + 3 + 12;                           // seat, then 12 mm to the outer face: an M4 x 12 fully in
gp_in   = gate_top + 0.8;                             // inner end clears the cam
gate_pin_z = [-7, 7];                                 // stop pins (M3 x 16 along X)
gi_h    = 12.5;                                       // half height: 4.2 mm over each pin hole
gi_x1   = gate_x + 8.2;                               // outer (+X) face
gi_ear  = [6, 7];                                     // mounting ears: [thickness along X, width]
gi_scr  = [for (sz = [-1, 1]) [gp_end - 8, sz * (gi_h + gi_ear[1] / 2)]];   // 2 x M3 x 16 into the pod, [y, z] local
gi_peg  = [for (sz = [-1, 1]) [gp_in + 5, sz * (gi_h + gi_ear[1] / 2)]];    // 2 x d4 locating pegs
module at_gate() { translate([0, 0, piv_z]) rotate([gate_phi, 0, 0]) children(); }
module gate_housing_solid() {   // the insert's envelope (shell.scad keeps clear of it)
  at_gate() {
    translate([pod_x1, gp_in, -gi_h]) cube([gi_x1 - pod_x1, gp_end - gp_in, 2 * gi_h]);
    translate([pod_x1, gp_in, -gi_h - gi_ear[1]]) cube([gi_ear[0], gp_end - gp_in, 2 * (gi_h + gi_ear[1])]);
  }
}
module gate_insert() {           // in pod coordinates
  difference() {
    union() {
      gate_housing_solid();
      at_gate() for (p = gi_peg) translate([pod_x1 + 0.01, p[0], p[1]]) rotate([0, -90, 0]) cylinder(d = 4, h = 3);
    }
    at_gate() {
      // plunger bore (12 x 16 + 0.3 a side), open at the inner end: plunger, spring and seat
      // go in from there on the bench, then the pins, then the insert onto the pod
      translate([gate_x - 6.3, gp_in - 1, -8.3]) cube([12.6, gp_seat + 3.2 - gp_in + 1, 16.6]);
      for (z = gate_pin_z) translate([pod_x1 - 1, gp_base - 9 - 1.5, z]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = gi_x1 - pod_x1 + 2);
      // M4 preload screw + nut trap at the outer end, nut slides in from -Z
      translate([gate_x, gp_seat, 0]) rotate([-90, 0, 0]) cylinder(d = m4_clear, h = 30);
      translate([gate_x, gp_end - 2 - m4_nut_h - 0.2, 0]) rotate([-90, 0, 0]) cylinder(d = m4_nut_af / cos(30), h = m4_nut_h + 0.2, $fn = 6);
      translate([gate_x - m4_nut_af / 2 / cos(30), gp_end - 2 - m4_nut_h - 0.2, -20]) cube([m4_nut_af / cos(30), m4_nut_h + 0.2, 20]);
      // slot for the roller axle's head, the whole length of the +X side
      translate([gate_x + 5.6, gp_in - 1, -3.2]) cube([gi_x1 - gate_x - 5.6 + 1, gp_end - gp_in + 2, 6.4]);
      // mounting screws: clearance through the ears, heads on the ears' outer face
      for (p = gi_scr) translate([pod_x1 - 1, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = m3_clear, h = gi_ear[0] + 2);
    }
  }
}
// what the pod gets for the insert: pilots, peg holes and bosses behind them
module gate_mount_solid() at_gate() for (p = concat(gi_scr, gi_peg)) translate([pod_x1 - 10, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = 8, h = 10);
module gate_mount_cut() at_gate() {
  for (p = gi_scr) translate([pod_x1 - 11, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = 12);
  for (p = gi_peg) translate([pod_x1 - 3.5, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = 4.4, h = 4);
}

// wire arc slot in (y, z) around the pivot: a d8 band at wire_r. Its top is a
// shallow arch, so it gets 45 deg sides from the end circles up to a flat bridge
// at the band's top (wire_r + 4; 4 mm under the rim at wire_r = 20).
function wire_c(b) = let(w = wire_r * wire_dir) [w[0] * cos(b) + w[1] * sin(b), -w[0] * sin(b) + w[1] * cos(b)];
module wire_band2d() for (a = [-lever_back : 5 : lever_fwd - 5]) hull() for (b = [a, min(a + 5, lever_fwd)])
  translate(wire_c(b)) circle(d = 8, $fn = 24);
module wire_slot2d() {
  cl = wire_c(-lever_back);  cr = wire_c(lever_fwd);
  kl = cl[1] - cl[0] + 4 * sqrt(2);  kr = cr[1] + cr[0] + 4 * sqrt(2);   // 45 deg tangents: z - y = kl, z + y = kr
  wire_band2d();
  intersection() {
    hull() { wire_band2d(); translate([(kr - kl) / 2, (kr + kl) / 2]) square(0.01, center = true); }
    translate([-100, min(cl[1], cr[1])]) square([200, wire_r + 4 - min(cl[1], cr[1])]);
  }
}

// ---- v0.7 bulkhead: a separate part that slides down between two rails onto the floor,
// 2 x M3 x 10 up through the floor into nuts in its foot. Printed flat, so its 608 pocket is
// round (in the pod it printed on its side); bearing 2 goes in and out on the bench; with it
// out, the crank bay is open from both sides. The screw holes are 0.4 oversize: fit the bolt
// and spacer through both bearings first, then tighten, and the bolt lines the two up.
bulk_t = 10;  bulk_w = 30;               // thickness along X, half width
bulk_fit = 0.15;                         // a side, in the rails and on the floor
bulk_rail = [3, 6, 48];                  // [lip, depth past the end, height]
bulk_scr = [for (sy = [-1, 1]) [bulk_x + bulk_t / 2, sy * 20]];   // M3 x 10 from below
bulk_nut_z = pod_wall + 4.5;             // nut trap: 5.5 AF M3 nut, slid in from the inboard face
module bulkhead() {              // in pod coordinates
  difference() {
    translate([bulk_x, -bulk_w, pod_wall]) cube([bulk_t, 2 * bulk_w, pod_lid_z - pod_wall]);
    px(bulk_x - 1, 0) cylinder(d = bearing_od + bearing_fit, h = bearing_w + 1);   // bearing 2, from the inboard face
    px(bulk_x + bearing_w - 1, 0) cylinder(d = 16, h = bulk_t);                     // the spacer touches only the inner race
    for (p = bulk_scr) {
      translate([p[0], p[1], pod_wall - 1]) cylinder(d = m3_clear, h = 11);
      translate([p[0], p[1], bulk_nut_z]) cylinder(d = (5.5 + 0.3) / cos(30), h = 2.4 + 0.3, $fn = 6);
      translate([bulk_x - 1, p[1] - (5.5 + 0.3) / 2, bulk_nut_z]) cube([p[0] - bulk_x + 1, 5.5 + 0.3, 2.4 + 0.3]);
    }
  }
}
// two U-channels on the floor that hold the bulkhead's ends
module bulk_rails() for (sy = [-1, 1]) difference() {
  translate([bulk_x - bulk_rail[0], sy > 0 ? bulk_w - 4 : -bulk_w - bulk_rail[1], 0])
    cube([bulk_t + 2 * bulk_rail[0], 4 + bulk_rail[1], bulk_rail[2]]);
  bulk_envelope();
}
module bulk_envelope() translate([bulk_x - bulk_fit, -bulk_w - bulk_fit, pod_wall]) cube([bulk_t + 2 * bulk_fit, 2 * (bulk_w + bulk_fit), 200]);
module bulk_slot() {
  bulk_envelope();
  // screws from below: heads sunk into the floor (1 mm left under them), holes 0.4 oversize
  for (p = bulk_scr) {
    translate([p[0], p[1], -1]) cylinder(d = 6.2, h = 1 + 3);
    translate([p[0], p[1], -1]) cylinder(d = m3_clear + 0.4, h = pod_wall + 2);
  }
}

module pod() {
  difference() {
    union() {
      difference() {
        intersection() { pod_shape(); translate([0, -100, 0]) cube([300, 200, pod_lid_z]); }
        hull() {
          translate([0, 0, pod_wall]) linear_extrude(1) offset(-pod_wall) polygon(pod_fp);
          translate([0, 0, pod_lid_z]) linear_extrude(20) offset(-pod_wall) polygon(pod_fp);
        }
      }
      // outer wall thickening, bulkhead, pot wall
      translate([pod_x1 - outer_wall, -30, 0]) cube([outer_wall, 60, pod_lid_z]);
      bulk_rails();
      translate([potw_x, -26, 0]) cube([3, 52, 84]);
      // idle-click pillar + guide sleeve under the coupler disc
      translate([click_x - 8, -10, 0]) cube([16, 20, 12]);
      // (top at 30: the roller axle's head passes over it when the plunger dips)
      translate([click_x, 0, 21]) difference() { cube([16, 20, 18], center = true); cube([12.6, 16.6, 20], center = true); }   // click plunger 12 x 16 + 0.3 a side
      // return-spring tubes (thrust towards the pilot, brake towards the front)
      // (run into the front / back wall, clipped to the pod's outline)
      intersection() {
        for (s = [-1, 1]) tube_solid(s, to = pod_y / 2);
        linear_extrude(pod_lid_z) polygon(pod_fp);
      }
      // lid screw blocks
      lid_blocks();
      // bosses for the afterburner gate insert
      gate_mount_solid();
      // desk-mount ear under the arm, with a gusset each side
      translate([pod_x1 - 1, -ear_w/2, 0]) cube([ear_len + 1, ear_w, ear_t]);
      for (y0 = [-ear_w/2, ear_w/2 - 3]) hull() {
        translate([pod_x1 - 1, y0, 0]) cube([1, 3, ear_gusset_h]);
        translate([pod_x1 + ear_len - 1, y0, 0]) cube([1, 3, ear_t]);
      }
    }
    // bearing 1 (outer wall, from outside) and bearing 2 (bulkhead, from inside)
    px(pod_x1 - bearing_w, pod_x1 + 1) translate([0, 0, 0]) cylinder(d = bearing_od + bearing_fit, h = bearing_w + 1);
    px(pod_x1 - outer_wall - 1, 0) cylinder(d = 16, h = outer_wall);
    bulk_slot();
    // pot (or the AS5600 plate's wires) + 2 x M3 pilots for the AS5600 plate
    px(potw_x - 1, 0) cylinder(d = pot_bushing_d + 0.4, h = 5);
    translate([potw_x + 1.5, 0, piv_z + 7.8]) cube([5, 1.6, 3], center = true);
    for (sy = [-1, 1]) translate([potw_x - 1, sy * sensor_plate_screw_y, piv_z]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = 5);
    gate_mount_cut();
    // desk-mount slot: M6 bolt, wood screw, or clamp on the flat
    hull() for (x = [pod_x1 + 11, pod_x1 + ear_len - 8]) translate([x, 0, -1]) cylinder(d = 6.6, h = ear_t + 2);
    // wire arc slot in the outer wall (follows the wire exit as the lever moves)
    translate([pod_x1 - outer_wall - 1, 0, piv_z]) rotate([90, 0, 90]) linear_extrude(outer_wall + 2) wire_slot2d();
    // click preload screw (M4 x 12): counterbore 6.5 deep so the head sits inside the
    // floor at the working preload, clearance, nut trap on the pillar
    translate([click_x, 0, -1]) cylinder(d = m4_clear, h = 30);
    translate([click_x, 0, -1]) cylinder(d = 8, h = 7.5);
    translate([click_x, 0, 12 - m4_nut_h - 0.2]) cylinder(d = m4_nut_af / cos(30), h = m4_nut_h + 0.21, $fn = 6);
    // return-spring bores, peg slots, preload screws (reachable from outside the pod)
    for (s = [-1, 1]) tube_cut(s);
    // arc slots for the two M4 drive pins (arm -> crank plate). Their ends ARE
    // the lever's hard stops: a yank on the lever goes pin -> 10 mm wall.
    // The slot's inner side (towards the pivot) is 0.4 mm deeper: its roof prints as a
    // steep overhang and may sag; the ends (the stops) don't move.
    for (d = drive_angles) for (a = [-lever_back : 5 : lever_fwd - 5]) hull() for (b = [a, min(a + 5, lever_fwd)], r = [drive_r, drive_r - 0.4])
      translate([pod_x1 - outer_wall - 1, 0, piv_z]) rotate([-b, 0, 0]) translate([0, r * cos(d), r * sin(d)])
        rotate([0, 90, 0]) cylinder(d = drive_slot_w, h = outer_wall + 2, $fn = 24);
    // room for the drive pin tips (M4 x 35 end 4 mm past the crank plate) where
    // they pass the brake tube's mouth: 0.8 mm clear, the tube bore stays closed
    for (d = drive_angles) for (a = [-lever_back : 5 : lever_fwd - 5]) hull() for (b = [a, min(a + 5, lever_fwd)])
      translate([arm_x0 + 13 - 35 - 0.8, 0, piv_z]) rotate([-b, 0, 0]) translate([0, drive_r * cos(d), drive_r * sin(d)])
        rotate([0, 90, 0]) cylinder(d = 4 + 1.2, h = crank_x0 - (arm_x0 + 13 - 35 - 0.8), $fn = 24);
    // lid screws: clearance through the block, captive nut in a slot open towards the inside
    lid_block_cuts();
    // joint to the console
    for (h = joint_holes) translate([pod_x0 - 1, h[0], h[1]]) rotate([0, 90, 0]) cylinder(d = m4_clear, h = pod_wall + 2);
    translate([pod_x0 - 1, joint_wire[0], joint_wire[1]]) rotate([0, 90, 0]) cylinder(d = 20, h = pod_wall + 2);
    // vents on the outer face
    // (roof sloped at 45 deg: a flat 1.2 mm roof would hang in the air)
    for (z = [12 : 7 : 33], y = [-55]) translate([pod_x1 - 1.2, y, z])
      hull() { cube([2, 30, 1.8]); translate([1.2, 0, 0]) cube([0.8, 30, 3]); }
    // v0.7 split: the upper front, back and console-side walls go to the lid (the seam
    // replaces the panel line). The body keeps the inner half of the wall pod_lip higher.
    split_cut();
    // rubber feet
    for (p = [[100, -70], [100, 70], [165, -60], [165, 60]]) translate([p[0], p[1], -1]) cylinder(d = 10.5, h = 2);
    // armour plates on the front and back faces (skin.scad): M3 through the wall, nut inside
    for (sy = [-1, 1], x = skin_pod_holes_x, z = skin_pod_holes_z)
      translate([x, sy * (85 + 1), z]) rotate([90, 0, 0]) cylinder(d = m3_clear, h = 8, center = true);
    // v0.6 shell: magnet pockets on the outer face, under the arm, for the
    // outer nacelle's rails (10 x 3 mm discs, glued)
    for (p = shell_magnets) translate([pod_x1 - mag_d[1] - 0.2, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = mag_d[0] + 0.3, h = mag_d[1] + 1);
  }
}

// ---- v0.7 split walls. A band of the pod's wall between z0 and z1, from the outer edge
// in by `inset`, everywhere except the outer wall's tower (x > pod_x1 - outer_wall - gap).
split_tab = [45, 10, 68];    // [y, half width, top]: keeps the console joint's upper M4 hole (y 45, z 60) in the body
module wall_band(z0, z1, inset, gap = 0) {
  intersection() {
    translate([0, 0, z0]) linear_extrude(z1 - z0) difference() { offset(1) polygon(pod_fp); offset(-inset) polygon(pod_fp); }
    translate([-1, -100, -1]) cube([pod_x1 - outer_wall - gap + 1, 200, 200]);
  }
}
module split_tab(c = 0) translate([pod_x0 - 1, split_tab[0] - split_tab[1] - c, pod_split_z - 1]) cube([pod_wall + 1 + c, 2 * (split_tab[1] + c), split_tab[2] - pod_split_z + 1 + c]);
module corner_keep(c = 0) for (sy = [-1, 1])
  translate([pod_x0 - 1, sy > 0 ? lid_corner[1] - c : -90, pod_split_z - 1]) cube([lid_corner[0] - pod_x0 + 1 + c, 90 - lid_corner[1] + c, 100]);
module split_cut() difference() {
  union() {
    wall_band(pod_split_z + pod_lip, pod_lid_z + 1, pod_wall + 0.01);
    wall_band(pod_split_z, pod_split_z + pod_lip + 0.01, pod_wall / 2);
  }
  split_tab();
  corner_keep();
}
module lid_walls() difference() {
  union() {
    wall_band(pod_split_z + pod_lip + 0.3, pod_lid_z + 0.01, pod_wall, 0.3);
    wall_band(pod_split_z + 0.3, pod_split_z + pod_lip + 0.31, pod_wall / 2 - 0.2, 0.3);
  }
  split_tab(0.3);
  corner_keep(0.3);
}
// lid screw blocks (see lid_bosses). Inboard: in the corner, gusset towards the corner edge, deep
// enough to stay 45 deg along the diagonal. Outboard: on the outer wall's inner face.
lid_wall_x1 = pod_x1 - pod_wall;
module lid_blocks() for (b = lid_bosses) let(sy = sign(b[1]), z0 = pod_lid_z - lid_blk_depth) {
  if (b[0] < bulk_x) let(xw = pod_x0 + pod_wall - 0.5, yw = sy * (pod_y / 2 - pod_wall + 0.5),
                         x1 = b[0] + lid_blk_half, y1 = b[1] - sy * lid_blk_half,
                         drop = norm([x1 - xw, y1 - yw]) + 0.5) hull() {
    translate([xw, min(yw, y1), z0]) cube([x1 - xw, abs(yw - y1), lid_blk_depth]);
    translate([xw, sy > 0 ? yw - 0.5 : yw, z0 - drop]) cube([0.5, 0.5, 0.01]);
  } else let(xi = b[0] - lid_blk_half, xw = lid_wall_x1 + 0.5) hull() {
    translate([xi, b[1] - lid_blk_half, z0]) cube([xw - xi, 2 * lid_blk_half, lid_blk_depth]);
    translate([xw - 0.5, b[1] - lid_blk_half, z0 - (xw - xi)]) cube([0.5, 2 * lid_blk_half, 0.01]);   // 45 deg
  }
}
module lid_block_cuts() for (b = lid_bosses) {
  // (the v0.6 shell's M3 x 30 cheek bolts end at z 80.3, inside this hole; a hole run on down through
  // the gusset left a floating region in Bambu's slice, 2026-10-26)
  translate([b[0], b[1], pod_lid_z - lid_blk_depth - 4]) cylinder(d = m3_clear, h = lid_blk_depth + 5);
  translate([b[0], b[1], pod_lid_z - lid_nut_cover - 2.7]) {
    rotate([0, 0, b[0] < bulk_x ? 0 : 180]) translate([0, -(5.5 + 0.3) / 2, 0]) cube([30, 5.5 + 0.3, 2.4 + 0.3]);
    cylinder(d = (5.5 + 0.3) / cos(30), h = 2.7, $fn = 6);
  }
}

// ribs under the lid's ceiling that drop over the tops of the pot wall and the bulkhead,
// so these two stand tied at both ends once the lid is on (they stood free from the floor)
module lid_ribs() {
  difference() {
    translate([potw_x - 2, -28, 80]) cube([7, 56, pod_h - 3 - 80 + 0.5]);
    translate([potw_x - 0.3, -30, 79]) cube([3.6, 60, 84 + 0.3 - 79]);
  }
  difference() {
    translate([bulk_x - 2, -32, pod_lid_z - 4]) cube([14, 64, pod_h - 3 - (pod_lid_z - 4) + 0.5]);
    translate([bulk_x - 0.3, -34, pod_lid_z - 5]) cube([10.6, 68, 5.3]);
  }
}

module pod_lid() {
  difference() {
    union() {
      intersection() { pod_shape(); translate([0, -100, pod_lid_z]) cube([300, 200, 50]); }
      lid_walls();
    }
    translate([0, 0, pod_lid_z - 1]) linear_extrude(pod_h - pod_lid_z - 3 + 1) offset(-pod_wall) polygon(pod_top);
    for (b = lid_bosses) translate([b[0], b[1], pod_lid_z - 1]) cylinder(d = m3_clear, h = 30);
    // flat seats for the M3 heads 4 mm above the split: the lid slopes there
    for (b = lid_bosses) translate([b[0], b[1], pod_lid_z + 4]) cylinder(d = 6.5, h = 20);
    // raised-panel groove on top
    translate([0, 0, pod_h - 0.8]) difference() {
      linear_extrude(2) offset(-8) polygon(pod_top);
      linear_extrude(2) offset(-10) polygon(pod_top);
    }
  }
  lid_ribs();
}

// -------------------------------------------------------------- console ----
con_fp = [[-con_x, -55], [-58, con_y0], [58, con_y0], [con_x, -55], [con_x, con_y1], [-con_x, con_y1]];
y_f = con_y0 + 10;  z_f = con_front_h;
theta = atan((con_rear_h - con_front_h) / (con_y1 - y_f));
L = (con_y1 - y_f) / cos(theta);
con_top = [[-con_x, 12], [-66, 0], [66, 0], [con_x, 12], [con_x, L], [-con_x, L]];

function pworld(p) = [p[0], y_f + p[1] * cos(theta), z_f + p[1] * sin(theta)];  // panel (x, s) -> world
module place_top() { translate([0, y_f, z_f]) rotate([theta, 0, 0]) children(); }

// [x, s, label(, label offset [dx, ds], default [0, -13]: under the button)]
// START's label went under its button, between the VIEW and CIRCLE seats, which cut its first and
// last letters; RIGHT's touched the DOWN seat by 0.15 (2026-10-24). START: above, under the bezel.
con_buttons = [
  [-46, 79, "UP"], [-46, 45, "DOWN"], [-63, 62, "LEFT"], [-29, 62, "RIGHT", [0.8, -13]],
  [ 46, 80, "START", [0, 13]], [30, 58, "VIEW"], [62, 58, "CIRCLE"],
];
function lbl_at(b) = [b[0], b[1]] + (len(b) > 3 ? b[3] : [0, -13]);
arm_ps = [0, 26];
led_ps = [24, 24];
bezel  = [0, L - 30, 70, 42];   // x, s, w, h
panel_bosses = [[-66, 16], [66, 16], [-66, L - 12], [66, L - 12]];
// 2026-10-24: the panel screws went into 8 mm columns standing up to 80 mm from the floor, threaded
// in the PETG: one snapped while tightening. Now a short block on the side wall under each screw
// (45 deg gusset below, prints without support) holds a captive M3 nut, slid in from inside; the
// screw pulls it up against 3 mm of solid block. Same holes: the printed panel still fits.
pnl_blk_depth = 10;     // under the panel
pnl_blk_y     = 7;      // half width along y
pnl_nut_cover = 3;      // block above the nut

module console() {
  difference() {
    union() {
      difference() {
        hull() {
          linear_extrude(0.01) polygon(con_fp);
          place_top() linear_extrude(0.01) polygon(con_top);
        }
        // hollow: hull up to the top plane only, then open the top separately
        // (hulling the opening too would cut through the slanted front wall)
        hull() {
          translate([0, 0, con_floor]) linear_extrude(0.01) offset(-con_wall) polygon(con_fp);
          place_top() translate([0, 0, -0.5]) linear_extrude(0.51) offset(-con_wall) polygon(con_top);
        }
        place_top() translate([0, 0, -0.5]) linear_extrude(30) offset(-con_wall) polygon(con_top);
      }
      // panel screw blocks: from the boss to the side wall, under the panel plane
      intersection() {
        for (b = panel_bosses) let(p = pworld(b), sx = sign(p[0]), xi = abs(p[0]) - 5, xw = con_x - con_wall + 0.5,
                                    zb = p[2] - pnl_blk_depth) hull() {
          translate([sx > 0 ? xi : -xw, p[1] - pnl_blk_y, zb]) cube([xw - xi, 2 * pnl_blk_y, pnl_blk_depth + 6]);
          translate([sx > 0 ? xw - 0.5 : -xw, p[1] - pnl_blk_y, zb - (xw - xi)]) cube([0.5, 2 * pnl_blk_y, 0.01]);   // 45 deg
        }
        place_top() translate([-100, -50, -100]) cube([200, L + 100, 100 - 0.05]);   // up to the panel's underside
      }
      // Pro Micro stops (USB to the rear)
      for (sx = [-1, 1]) translate([sx * 10.2 - 1, con_y1 - con_wall - 36, 0]) cube([2, 36, con_floor + 3]);
    }
    // panel screws: clearance through the block, captive nut (5.5 AF, 2.4) in a slot open towards the middle
    for (b = panel_bosses) let(p = pworld(b), sx = sign(p[0])) {
      translate([p[0], p[1], p[2] - pnl_blk_depth - 4]) cylinder(d = m3_clear, h = pnl_blk_depth + 5);
      translate([p[0], p[1], p[2] - pnl_nut_cover - 2.7]) rotate([0, 0, sx > 0 ? 180 : 0])
        translate([0, -(5.5 + 0.3) / 2, 0]) cube([30, 5.5 + 0.3, 2.4 + 0.3]);
      translate([p[0], p[1], p[2] - pnl_nut_cover - 2.7]) cylinder(d = (5.5 + 0.3) / cos(30), h = 2.7, $fn = 6);
    }
    translate([0, con_y1, con_floor + 7]) cube([14, 10, 11], center = true);   // USB
    for (sx = [-1, 1]) {
      for (h = joint_holes) translate([sx * (con_x + 1), h[0], h[1]]) rotate([0, 90, 0]) cylinder(d = m4_clear, h = 10, center = true);
      translate([sx * (con_x + 1), joint_wire[0], joint_wire[1]]) rotate([0, 90, 0]) cylinder(d = 20, h = 10, center = true);
    }
    // feet
    for (p = [[-60, -55], [60, -55], [-60, 60], [60, 60]]) translate([p[0], p[1], -1]) cylinder(d = 10.5, h = 2);
    // front armour plate (skin.scad): M3 through the front wall, nut inside
    for (sx = [-1, 1]) translate([sx * skin_con_hole_x, con_y0 + 10 * skin_con_hole_z / z_f - 1, skin_con_hole_z])
      rotate([-90, 0, 0]) cylinder(d = m3_clear, h = 8, center = true);
  }
}

// USB strain relief: a block straddling the two Pro Micro stops, pressed against
// the rear wall. The cable (d 4.3) is pinched between base and cap by 2 x M3 x 10;
// a pull from outside lands on the wall, never on the Arduino's socket.
usb_cable_d = 4.3;
usb_z  = con_floor + 7;                     // window centre = cable centre = split plane
usb_y  = [con_y1 - con_wall - 16, con_y1 - con_wall - 0.1];
usb_hx = 17;                                // half width
usb_scr = [[-13.5, usb_y[0] + 8], [13.5, usb_y[0] + 8]];
usb_cap_t = 5;
module usb_groove() translate([0, usb_y[0] - 1, usb_z]) rotate([-90, 0, 0]) cylinder(d = usb_cable_d, h = 20);
module usb_base() {
  difference() {
    translate([-usb_hx, usb_y[0], con_floor]) cube([2 * usb_hx, usb_y[1] - usb_y[0], usb_z - 0.2 - con_floor]);
    usb_groove();
    for (sx = [-1, 1]) translate([sx * 10.2 - 1.3, usb_y[0] - 1, con_floor - 1]) cube([2.6, 20, 3 + 1.4]);   // over the stops
    for (p = usb_scr) translate([p[0], p[1], con_floor + 1]) cylinder(d = m3_pilot, h = 10);
  }
}
module usb_cap() {
  difference() {
    translate([-usb_hx, usb_y[0], usb_z + 0.2]) cube([2 * usb_hx, usb_y[1] - usb_y[0], usb_cap_t - 0.2]);
    usb_groove();
    for (p = usb_scr) translate([p[0], p[1], usb_z - 1]) cylinder(d = m3_clear, h = 10);
  }
}

module panel() {
  difference() {
    place_top() union() {
      linear_extrude(panel_t) polygon(con_top);
      // display bezel
      translate([bezel[0], bezel[1], panel_t]) hull() {
        linear_extrude(0.01) square([bezel[2], bezel[3]], center = true);
        linear_extrude(6) square([bezel[2] - 6, bezel[3] - 6], center = true);
      }
    }
    place_top() {
      for (b = con_buttons) {
        translate([b[0], b[1], -1]) cylinder(d = btn_d + tol, h = 10);
        // 0.6 mm square seat for the colored escutcheon (skin.scad) - keeps it square
        translate([b[0], b[1], panel_t - 0.6]) cube([skin_esc + 0.4, skin_esc + 0.4, 2], center = true);
        translate(concat(lbl_at(b), panel_t - 0.6)) linear_extrude(1)
          text(b[2], size = 3.2, font = label_font, halign = "center", valign = "center");
      }
      // ARM: the M6 bushing toggle switch (flip up = armed), with the printed red
      // guard (shell.scad guard()) clamped under its panel nut
      translate([arm_ps[0], arm_ps[1], -1]) cylinder(d = arm_bush_d, h = 10);
      translate([led_ps[0], led_ps[1], -1]) cylinder(d = led_d + tol, h = 10);
      translate([led_ps[0], led_ps[1] - 8, panel_t - 0.6]) linear_extrude(1)
        text("ARMED", size = 3, font = label_font, halign = "center", valign = "center");
      translate([arm_ps[0], arm_ps[1] - 23, panel_t - 0.6]) linear_extrude(1)
        text("ARM", size = 3.4, font = label_font, halign = "center", valign = "center");
      // display hood (skin.scad): 2 x M3 through the panel, nuts underneath
      for (sx = [-1, 1]) translate([sx * skin_hood_hole_x, bezel[1] + skin_hood_hole_s, -1]) cylinder(d = m3_clear, h = 10);
      // display window (1.3" OLED behind it) with a lip for the glass
      translate([bezel[0], bezel[1], 0]) {
        cube([36, 20, 30], center = true);
        translate([0, 0, -1]) cube([36 + 4, 34 + 1, 5], center = true);   // 1.5 mm pocket under the panel
      }
    }
    for (b = panel_bosses) let(p = pworld(b)) translate([p[0], p[1], p[2] - 5]) cylinder(d = m3_clear, h = 20);
    // flat seats for the M3 heads: the screws are vertical, the panel slopes
    for (b = panel_bosses) let(p = pworld(b))
      translate([p[0], p[1], p[2] + panel_t / cos(theta) - 3.4 * tan(theta)]) cylinder(d = 6.5, h = 10);
  }
}

// ----------------------------------------------- bluejet flip cover ---------
// Hinge along X towards the display; flip the cover up to reach the button.
// Hinge pin: a 30 mm piece of 1.75 mm filament.
hinge_y = 20;  hinge_z = 7;  knuckle_r = 3.5;  pin_d = 1.95;

module arm_base() {
  difference() {
    union() {
      translate([-17, -17, 0]) cube([34, hinge_y + 4 + 17, 3]);
      for (sx = [-1, 1]) hull() {
        translate([sx * 11.75, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(r = knuckle_r, h = 10.5, center = true);
        translate([sx * 11.75 - 5.25, hinge_y - knuckle_r, 0]) cube([10.5, 2 * knuckle_r, 1]);
      }
    }
    translate([0, 0, -1]) cylinder(d = 21, h = 5);
    for (sx = [-1, 1]) translate([sx * 12, -12, -1]) cylinder(d = m3_clear, h = 5);
    translate([0, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(d = pin_d, h = 40, center = true);
  }
}

module arm_hood() {
  h = 14;  w = 2;
  difference() {
    union() {
      difference() {
        translate([-17, -17, 3]) cube([34, 32.5, h]);
        translate([-17 + w, -17 + w, 2]) cube([34 - 2 * w, 32.5 - 2 * w, h - 1]);
      }
      translate([-8, -20, 3]) cube([16, 3.5, 2]);
      hull() {
        translate([0, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(r = knuckle_r, h = 12.4, center = true);
        translate([-6.2, 13.5, 3]) cube([12.4, 2, h]);
      }
    }
    translate([0, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(d = pin_d + 0.15, h = 40, center = true);
    for (i = [-3 : 3]) translate([i * 8, 0, 3 + h - 0.6]) rotate([0, 0, 45]) cube([2.5, 40, 2], center = true);
  }
}

// v0.6 console lid: with the shell, the buttons, the ARM toggle, the LED and the
// OLED all live in the shell, so the lid is a plain plate: the same outline,
// screws and fit as panel(), no holes or labels, three rounded slots for the
// wiring (the cheek harnesses left and right, the strip and screen at the front).
panel_lid_slots = [[-55, 40, 40, 14], [55, 40, 40, 14], [0, 14, 30, 12]];   // [x, s, length, width]
module panel_lid() {
  difference() {
    place_top() linear_extrude(panel_t) polygon(con_top);
    place_top() for (sl = panel_lid_slots) translate([sl[0], sl[1], -1])
      hull() for (dx = [-1, 1]) translate([dx * (sl[2] - sl[3]) / 2, 0, 0]) cylinder(d = sl[3], h = panel_t + 2);
    for (b = panel_bosses) let(p = pworld(b)) translate([p[0], p[1], p[2] - 5]) cylinder(d = m3_clear, h = 20);
  }
}

module arm_cover(open = 0) {
  place_top() translate([arm_ps[0], arm_ps[1], panel_t]) {
    arm_base();
    translate([0, hinge_y, hinge_z]) rotate([-open, 0, 0]) translate([0, -hinge_y, -hinge_z]) arm_hood();
  }
}

// ------------------------------------------------------------ preview ------
module body_preview() {
  for (m = [0, 1]) mirror([m, 0, 0]) { color("DimGray") pod(); color("SlateGray") pod_lid(); }
  color("DimGray") console();
  color("Silver") panel();
  color("Red") arm_cover(0);
}

module place() { if (mirror_left) mirror([1, 0, 0]) children(); else children(); }

if (part == "pod")      place() pod();
if (part == "pod_lid")  place() translate([0, 0, pod_h]) rotate([180, 0, 0]) pod_lid();   // top on the bed
// gate insert, standing on its outer end (the bore is vertical)
// bulkhead, flat on its outboard face: the bearing pocket opens upward, so its floor (the ledge the
// bearing sits on) is printed on solid material, not bridged. The same part for both sides.
if (part == "bulkhead") rotate([0, 0, 90]) rotate([0, 90, 0]) translate([-(bulk_x + bulk_t), 0, 0]) bulkhead();
if (part == "gate_insert") place() translate([0, 0, gp_end]) rotate([-90, 0, 0]) rotate([-gate_phi, 0, 0]) translate([0, 0, -piv_z]) gate_insert();
if (part == "console")  console();
if (part == "panel")    rotate([-theta, 0, 0]) translate([0, -y_f, -z_f]) panel();       // flat on the bed
if (part == "panel_lid") rotate([-theta, 0, 0]) translate([0, -y_f, -z_f]) panel_lid(); // v0.6, flat on the bed
if (part == "usb_base") translate([0, 0, -con_floor]) usb_base();
if (part == "usb_cap")  translate([0, 0, usb_z + usb_cap_t]) rotate([180, 0, 0]) usb_cap();   // groove up
if (part == "arm_base") arm_base();
if (part == "arm_hood") translate([0, 0, 17]) rotate([180, 0, 0]) arm_hood();
if (part == "all")      body_preview();

// accessors for other files that `use` this one (marketing/parts.scad)
function body_buttons()  = con_buttons;
function body_arm_ps()   = arm_ps;
function body_led_ps()   = led_ps;
function body_bezel()    = bezel;
function body_hinge()    = [hinge_y, hinge_z];
function body_pod_fp()   = pod_fp;
function body_con_fp()   = con_fp;
function body_pod_top()  = pod_top;
function body_lid_bosses() = lid_bosses;
function body_panel()    = [y_f, z_f, theta, L];     // place_top() frame + panel length
