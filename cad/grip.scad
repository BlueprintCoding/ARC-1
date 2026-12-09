// PodWheel - grip head + twist grip (sits on the lever arm's peg)
// Modelled as the RIGHT hand: grip points +X (outboard), pilot sits at -Y.
// v0.7 head (2026-10-21, from photos of the real grip): the hand wraps the head
// itself. Thumb button in the inboard cap (where the thumb lands), index-finger
// trigger on the front flat, no top button (the palm rests there). Rounded where
// the hand is; 45 deg chamfers on the inboard side, which prints face down. The
// neck runs neck_d down over the arm and hides the joint. Twisting the grip =
// pitch; two 5 mm springs in an arc groove centre it.
//
//   part = "head" | "head_cover" | "grip" | "retainer" | "pot_hub" | "twist_shims" | "motor_sleeve" | "all"
include <params.scad>
use <arm.scad>

part = "all";
mirror_left = false;

head_r  = 5;                 // edge round (outboard) / chamfer (inboard)
neck_d  = 24;                // how far the head runs down over the arm
front_flat = 24;             // trigger flat, y
trigger = [-4, grip_z];      // [x, z] on the front flat
thumb   = [-8, grip_z];      // [y, z] on the cap: 8 mm towards the pilot keeps its body 3 mm off the trigger's
btn_depth = 17;              // 16 mm stainless button: thread + tabs behind the panel (measured)
btn_nut_d = 24;              // room for its nut
cap_t   = 5.4;               // inboard cap (the head cover); not 5: that plane is a face of the core
cap_scr_r = 22.5;            // 4 x M3 x 10 at the rim, out of the way of the opening
cap_scr_a = [35, 145, 215, 325];          // angle from +Y in the YZ plane
open_d  = 38;                // opening behind the cap, on the grip axis
cav_x1  = 8;                 // cavity reaches to x = 8 (button tabs, wires into the axle)
cav_y   = 19;  cav_z0 = 33;  // cavity: |y| <= 19, floor above the peg socket (z 31)
groove_d = 6;               // twist spring groove depth below the head face (x = head_x1)
pot_slot = [15.4, 12];
// head -> arm: 2 x M3 x 12 along Y through the neck into the arm's front and back edges,
// 7 below its top (no cross bolt through the peg and the wires any more). Heads seat
// neck_scr_seat [back, front] off the axis, on 3 / 2.2 mm of neck wall (the arm's back edge
// leans out to 18.65 there); tips at 10 / 7.5 from the axis, clear of the wire channel (r 4).
neck_scr_z = -7;  neck_scr_seat = [22, 19.5];       // axle tip slot for the twist pot's board: width, length (board 14.83 wide)

function cap_scr(a) = [cap_scr_r * sin(a), grip_z + cap_scr_r * cos(a)];   // [y, z]

// The arm's top in the head frame (y, z), swept down so the head can slide straight
// onto it: at each height the socket holds the arm at that height and above.
module arm_top_2d() translate([-arm_top[0], -arm_top[1]]) arm_lobe(1);
module neck_socket_2d() intersection() {
  hull() { arm_top_2d(); translate([0, -60]) arm_top_2d(); }   // convex lobe swept downwards...
  translate([-60, -neck_d - 1]) square([120, neck_d + 1]);     // ...within the neck
}
// socket in X: arm faces + 0.3, + 1 more on the outer face for the 0.8 mm rivet domes
sock_x = [-arm_t/2 - 0.3, arm_t/2 + 1.3];

// convex core: head cylinder, neck over the arm, flare into the grip, front flat
module head_core() intersection() {
  hull() {
    translate([head_x0 + head_r, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = head_d - 2 * head_r, h = head_x1 - head_x0 - 2 * head_r);
    translate([sock_x[0] - 3 + head_r, 0, 0]) rotate([90, 0, 90]) linear_extrude(sock_x[1] - sock_x[0] + 6 - 2 * head_r)
      offset(delta = 3 - head_r) neck_socket_2d();
    translate([head_x1 - head_r - 1, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = 46 - 2 * head_r, h = 1);
  }
  translate([-100, -100, -neck_d + head_r]) cube([200, 100 + front_flat - head_r, 300]);   // front flat; neck ends at -neck_d
}
// rounding tool: half sphere outboard, 45 deg cone inboard (no drooping overhang face down)
module head_tool() {
  intersection() { sphere(head_r, $fn = 24); translate([0, -head_r, -head_r]) cube(2 * head_r); }
  rotate([0, -90, 0]) cylinder(r1 = head_r, r2 = 0, h = head_r, $fn = 24);
}
module head_shell() minkowski() { head_core(); head_tool(); }
// the cap is the whole inboard end of the head, cap_t thick: the head prints standing on the cut
module cap_zone() translate([head_x0 - 10, -100, -100]) cube([10 + cap_t, 200, 300]);

module head() {
  difference() {
    union() {
      head_shell();
      // grip axle
      translate([head_x1 - 1, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = axle_od, h = axle_len + 1);
    }
    cap_zone();
    // opening behind the cap, plus room for the thumb button's nut
    translate([head_x0 + cap_t - 1, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = open_d, h = -11 - head_x0 - cap_t + 1);
    translate([head_x0 + cap_t - 1, thumb[0], thumb[1]]) rotate([0, 90, 0]) cylinder(d = btn_nut_d + 1, h = 6);
    // cavity: button bodies, wires, the trigger's nut
    translate([-11.5, -cav_y, cav_z0]) cube([cav_x1 + 11.5, 2 * cav_y, grip_z + open_d / 2 - cav_z0]);
    // arm socket (neck) + peg socket + 2 x M3 x 12 neck screws (along Y)
    translate([sock_x[0], 0, 0]) rotate([90, 0, 90]) linear_extrude(sock_x[1] - sock_x[0]) offset(delta = 0.3) neck_socket_2d();
    translate([0, 0, -1]) cylinder(d = peg_d + 0.4, h = 32);
    for (s = [-1, 1]) translate([0, s * 40, neck_scr_z]) rotate([s * 90, 0, 0]) {
      cylinder(d = m3_clear, h = 40);
      cylinder(d = 6.2, h = 40 - neck_scr_seat[(s + 1) / 2]);
    }
    // wires: socket -> cavity -> axle
    cylinder(d = 9, h = cav_z0 + 2);
    translate([0, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = 10, h = head_x1 + 1);
    // axle bore
    translate([head_x1 - 8, 0, grip_z]) rotate([0, 90, 0]) cylinder(d = axle_id, h = axle_len + 10);
    // retainer screw pilots in the axle tip
    for (a = [0, 180]) translate([head_x1 + axle_len - 10, 0, grip_z]) rotate([a, 0, 0])
      translate([0, (axle_od + axle_id)/4, 0]) rotate([0, 90, 0]) cylinder(d = m3_pilot - 0.1, h = 12);
    // slot for the twist pot's board (underneath, 90 deg from the retainer screws): the pot body
    // fits the bore, its board doesn't. The board in the slot also stops the body turning.
    translate([head_x1 + axle_len - pot_slot[1], -pot_slot[0] / 2, grip_z - axle_od / 2 - 1]) cube([pot_slot[1] + 1, pot_slot[0], axle_od / 2 - 4]);
    // spring groove (centred on top), 6 deep: its floor (x = 10) stays 2 mm clear of the cavity
    // (x <= 8). At 9 deep it opened into the cavity and a spring could drop inside (2026-10-21).
    translate([head_x1 - groove_d, 0, grip_z]) rotate([0, 90, 0]) rotate([0, 0, 90]) arc_slot(spring_r, spring_w, spring_arc, groove_d + 1);
    // trigger: 4 mm panel, room for the nut inside
    translate([trigger[0], front_flat - 5, trigger[1]]) rotate([-90, 0, 0]) cylinder(d = btn_d + tol, h = 6);
    translate([trigger[0], front_flat - 4 - btn_depth, trigger[1]]) rotate([-90, 0, 0]) cylinder(d = btn_nut_d, h = btn_depth);
    // cap screw pilots (8.5 deep: the cavity starts at x = -11.5)
    for (a = cap_scr_a) let(p = cap_scr(a)) translate([head_x0 + cap_t - 0.5, p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = m3_pilot, h = 8.5);
  }
}

module arc_slot(r, w, arc, depth) {
  rotate([0, 0, 90 - arc/2]) rotate_extrude(angle = arc) translate([r - w/2, 0]) square([w, depth]);
}

// Inboard cap (the head cover), in the head frame: the thumb button sits in it, so it is
// fitted and wired before the cap goes on. 4 x M3 x 10, heads in 3 mm counterbores.
module head_cover() difference() {
  intersection() { head_shell(); cap_zone(); }
  translate([head_x0 - 1, thumb[0], thumb[1]]) rotate([0, 90, 0]) cylinder(d = btn_d + tol, h = 10);
  translate([head_x0 + cap_t - 1, thumb[0], thumb[1]]) rotate([0, 90, 0]) cylinder(d = btn_nut_d, h = 2);   // 4 mm panel at the button
  for (a = cap_scr_a) let(p = cap_scr(a)) translate([head_x0 - 1, p[0], p[1]]) rotate([0, 90, 0]) {
    cylinder(d = m3_clear, h = 10);
    cylinder(d = 6.2, h = 1 + 3);
  }
}

// Pot carrier: screws to the axle tip, pot hangs inside the axle, M7 nut outside.
module retainer() {
  difference() {
    cylinder(d = retainer_d, h = retainer_t);
    translate([0, 0, -1]) cylinder(d = pot_bushing_d + 0.4, h = retainer_t + 2);
    for (a = [0, 180]) rotate([0, 0, a]) translate([(axle_od + axle_id)/4, 0, -1]) cylinder(d = m3_clear, h = retainer_t + 2);
    // no pocket for the pot's anti-rotation tab: its guessed place was wrong (plate 16,
    // 2026-10-21) and the board in the axle slot already keeps the pot body from turning.
    // Snap the tab off.
  }
}

// Haptics: holds the vibration motor inside the axle, pushed down to the
// bottom of the bore before the pot goes in. Glue it so it can't rattle.
//   coin: 10 x 2.7 mm flat motor, face down in a pocket (its weight spins inside the can)
//   erm:  6 x 12 mm cylinder motor with an open eccentric weight
module motor_sleeve() {
  l = 30;
  difference() {
    cylinder(d = axle_id - 0.4, h = l);
    if (motor_type == "coin") {
      translate([0, 0, -0.01]) cylinder(d = coin_d + 0.4, h = coin_h + 0.4);
    } else {
      translate([0, 0, -0.01]) cylinder(d = motor_d + 0.3, h = motor_l + 0.6);         // motor body
      translate([0, 0, motor_l + 0.5]) cylinder(d = motor_weight_d + 0.6, h = 7);      // spinning weight
    }
    translate([(axle_id - 0.4) / 2 - 2.6, -2.2, -1]) cube([4, 4.4, l + 2]);           // wire channel
  }
}

// Grip, local axis +Z from the head face (print it standing on the closed end). v0.8: a 2.45 mm TPU
// tube with axial ridges, riding on 8 bore ribs; thin flanges (grip_root_d, grip_ridges in params.scad).
function grip_len() = axle_len - 0.9 + retainer_t + 5.4 + 16;
module grip() {
  bore_l = axle_len - 0.9;      // stops short of the retainer -> 0.4 mm axial play
  cap0   = bore_l + retainer_t + 5.4;
  len    = cap0 + 16;
  difference() {
    union() {
      cylinder(d = grip_root_d, h = len);
      // closed end at full diameter from 2 mm before the retainer pocket (31.8 in a 32 tube = 0.1 wall)
      translate([0, 0, bore_l - 2]) cylinder(d = grip_od, h = len - bore_l + 2);
      // axial ridges between the inner flange's cone and the closed end
      for (i = [0 : grip_ridges - 1]) rotate([0, 0, i * 360 / grip_ridges]) hull() {
        translate([grip_od / 2 - grip_ridge_w / 2, 0, 7]) cylinder(d = grip_ridge_w, h = bore_l - 9, $fn = 16);
        translate([grip_root_d / 2 - grip_ridge_w / 2, 0, 7]) cylinder(d = grip_ridge_w, h = bore_l - 9, $fn = 16);
      }
      cylinder(d = 46, h = 2);                                   // inner flange (covers the spring groove)
      translate([0, 0, 2]) cylinder(d1 = 46, d2 = grip_od, h = 5);    // 45 deg: it prints upside down
      translate([0, 0, len - 6]) cylinder(d1 = grip_od, d2 = 40, h = 2);  // outer flange
      translate([0, 0, len - 4]) cylinder(d = 40, h = 4);
      rotate([0, 0, 90]) translate([spring_r - 2, -tab_w/2, -groove_d + 0.5]) cube([4, tab_w, groove_d]);  // spring tab, 1 mm off the groove floor
    }
    translate([0, 0, -1]) cylinder(d = axle_od + 0.6, h = bore_l + 1);
    // bore relief between the ribs that ride on the axle; line a gap up with each retainer screw head
    // to slide the grip on (heads reach r 13.75, ribs r 13.55, gaps r 14.15)
    translate([0, 0, -1]) difference() {
      cylinder(d = axle_od + 0.6 + 2 * grip_bore_relief, h = bore_l + 1);
      for (i = [0 : grip_bore_ribs - 1]) rotate([0, 0, 360 / grip_bore_ribs * (i + 0.5)])
        translate([0, -grip_bore_rib_w / 2, -1]) cube([axle_od, grip_bore_rib_w, bore_l + 3]);
    }
    translate([0, 0, bore_l - 0.01]) cylinder(d = retainer_pocket_d, h = cap0 - bore_l);
    // hex pocket for the PETG pot hub (TPU can't hold the grub), + a hole to reach the hub's grub
    translate([0, 0, cap0 - 0.01]) rotate([0, 0, 30]) cylinder(d = (hub_af + 0.3) / cos(30), h = hub_l + 0.2, $fn = 6);
    translate([0, 0, cap0 + hub_grub_z()]) rotate([0, 90, 0]) translate([0, 0, hub_af / 2 - 1]) cylinder(d = 5.5, h = grip_od);
    // end-cap groove
    translate([0, 0, len - 0.8]) difference() { cylinder(d = 34, h = 2); translate([0, 0, -1]) cylinder(d = 30, h = 4); }
  }
}

// Pot hub (PETG), in the grip frame from z = cap0: the pot shaft (from the axle tip at bore_l + 0.4)
// reaches hub_engage() into it. M3 x 3 grub in a short M3 heat-set insert, at the bottom of a 5 mm hole
// (it threaded straight into the PETG before, which LESSONS 3b / 5v say never to do for a clamp).
// One flat faces +X (the grip's access hole): turn the hub until its hole shows through.
function hub_engage() = axle_len - 0.5 + pot_shaft_len - (axle_len - 0.9 + retainer_t + 5.4);
function hub_grub_z() = hub_engage() / 2;
module pot_hub() difference() {
  rotate([0, 0, 30]) cylinder(d = hub_af / cos(30), h = hub_l, $fn = 6);
  translate([0, 0, -1]) cylinder(d = pot_shaft_d + pot_shaft_fit, h = hub_engage() + 1.5);
  translate([0, 0, hub_grub_z()]) rotate([0, 90, 0]) {
    cylinder(d = m3_clear, h = 7);                                       // grub passage to the shaft
    ins0 = (pot_shaft_d + pot_shaft_fit) / 2 + 0.4;                      // insert stops 0.4 short of the bore
    translate([0, 0, ins0]) cylinder(d = m3_insert_d, h = m3_insert_l + 0.2);
    translate([0, 0, ins0 + m3_insert_l + 0.2]) cylinder(d = max(5, m3_insert_d + 1), h = 6);   // access for the iron and the key
  }
}

// Twist spring shims: one behind each spring, against the groove's end face. 5.5 wide (groove 6),
// 5 deep (groove 6); a pair of each thickness, laid out flat.
module twist_shims() for (i = [0 : len(twist_shims) - 1], j = [0, 1])
  translate([i * 10, j * 9, 0]) cube([5.5, 5, twist_shims[i]]);

// ------------------------------------------------------------ preview ------
module grip_preview(twist = 0) {
  color("DimGray") head();
  color("Gray") head_cover();
  color("OrangeRed") translate([head_x1 + 0.5, 0, grip_z]) rotate([twist, 0, 0]) rotate([0, 90, 0]) rotate([0, 0, 90]) grip();
}

module place() { if (mirror_left) mirror([1, 0, 0]) children(); else children(); }

if (part == "head")       place() rotate([0, -90, 0]) translate([-head_x0, 0, 0]) head();  // inboard face down
if (part == "head_cover") place() rotate([0, 90, 0]) translate([-head_x0 - cap_t, 0, -grip_z]) head_cover();  // inner face down
if (part == "grip")       place() rotate([180, 0, 0]) grip();
if (part == "retainer")   retainer();
if (part == "motor_sleeve") motor_sleeve();
if (part == "pot_hub")    translate([0, 0, hub_l]) rotate([180, 0, 0]) pot_hub();   // closed end down
if (part == "twist_shims") twist_shims();
if (part == "all")        grip_preview();

// accessors for other files that `use` this one (marketing/parts.scad)
function grip_thumb()   = [head_x0, thumb[0], thumb[1]];
function grip_trigger() = [trigger[0], front_flat, trigger[1]];
function grip_neck_screws() = [neck_scr_z, neck_scr_seat];   // [z, [back, front] seat off the axis]
function grip_cap_screws()  = [for (a = cap_scr_a) cap_scr(a)];   // [y, z] of the 4 cap screws
function grip_groove_d()    = groove_d;
