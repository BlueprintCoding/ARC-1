// Pieces for the guide's 3D step animations (docs/guide/build_anim.py).
// Every piece is in its assembled place, right side, lever at idle, in pod
// coordinates (pivot axis along X at y = 0, z = piv_z). Hardware is drawn
// simply: hex heads, plain shanks, rings for the bearings.
include <../../cad/body.scad>
use <../../cad/arm.scad>
use <../../cad/spring.scad>
use <../../cad/grip.scad>
use <../../cad/skin.scad>
use <../../cad/shell.scad>

piece = "";
$fn = 36;

module along_x(x0, len) translate([x0, 0, 0]) rotate([0, 90, 0]) cylinder(d = 1, h = len);
module hex(af, h) cylinder(d = af / cos(30), h = h, $fn = 6);
module bolt(d, len, af, head) {          // along +Z: head z = -head .. 0, shank 0 .. len
  translate([0, 0, -head]) hex(af, head);
  cylinder(d = d, h = len, $fn = 20);
}
module socket_screw(d, len, hd, head) {  // socket head cap / button
  translate([0, 0, -head]) difference() { cylinder(d = hd, h = head, $fn = 24); translate([0, 0, -1]) cylinder(d = hd * 0.45, h = head * 0.7 + 1, $fn = 6); }
  cylinder(d = d, h = len, $fn = 16);
}
module nut(af, h, d) difference() { hex(af, h); translate([0, 0, -1]) cylinder(d = d, h = h + 2, $fn = 16); }
module bearing(od, id, w) difference() {
  cylinder(d = od, h = w, $fn = 48);
  translate([0, 0, -1]) cylinder(d = id, h = w + 2, $fn = 24);
  for (z = [-1, w - 0.4]) translate([0, 0, z]) difference() { cylinder(d = od - 2.4, h = 1.4, $fn = 48); translate([0, 0, -1]) cylinder(d = id + 3, h = 4, $fn = 24); }
}
module helix(d, wire, len, coils)        // along +Z
  linear_extrude(height = len, twist = 360 * coils, slices = coils * 16)
    translate([d/2 - wire/2, 0]) circle(d = wire, $fn = 8);
module at_pivot() translate([0, 0, piv_z]) rotate([0, 90, 0]) children();   // local +Z = world +X
// pod world frame -> spring tube frame: +Z along u (outwards), at the tube axis
module on_u(s, u) on_side(s) translate([u, 0, 0]) rotate([0, 90, 0]) children();
click_cx = click_x;
click_z0 = piv_z - coupler_disc_d / 2 - 18;

// ---- pod + bearings
if (piece == "pod")       pod();
// v0.7: the bulkhead is its own part, 2 x M3 x 10 up through the floor into nuts in its foot
if (piece == "bulkhead")  bulkhead();
if (piece == "bulk_screws") for (p = bulk_scr) { translate([p[0], p[1], 3]) socket_screw(3, 10, 5.5, 3); translate([p[0], p[1], bulk_nut_z]) nut(5.5, 2.4, 3); }
if (piece == "bearing1")  translate([pod_x1 - bearing_w, 0, 0]) at_pivot() bearing(22, 8, 7);
if (piece == "bearing2")  translate([bulk_x, 0, 0]) at_pivot() bearing(22, 8, 7);
// ---- return springs (s = -1 thrust, pilot side; +1 brake, front)
for (s = [-1, 1]) let(n = s < 0 ? "_t" : "_b") {
  if (piece == str("plunger", n)) on_side(s) translate([u_head(s), 0, 0]) plunger(s);
  if (piece == str("spring", n))  on_u(s, u_spring(s)) helix(s < 0 ? 9 : 10, s < 0 ? 1.0 : 1.4, u_seat(s) - u_spring(s), s < 0 ? 9 : 6);
  if (piece == str("seat", n))    on_u(s, u_seat(s)) cylinder(d = tube_bore - 0.6, h = 3);
  if (piece == str("peg", n))     on_side(s) translate([u_peg(s), 0, tube_z_peg()]) rotate([180, 0, 0]) socket_screw(3, 10, 5.5, 3);
  if (piece == str("m5nut", n))   on_u(s, u_cap(s) + 1) nut(8, 4, 5);
  if (piece == str("m5", n))      on_u(s, u_cap(s) + (s < 0 ? 25 : 35)) rotate([180, 0, 0]) socket_screw(5, s < 0 ? 25 : 35, 8.5, 5);
}
function tube_z_peg() = tube_bore / 2 + tube_wall;   // the peg goes down into the plunger from the slot on top
// ---- lever group (turns with the lever)
if (piece == "crank")     { crank(); translate([tube_x - roller_w/2, 0, tube_z]) rotate([0, 90, 0]) bearing(roller_d, 3, roller_w);
                            translate([tube_x - roller_w/2 - 2, 0, tube_z]) rotate([0, 90, 0]) socket_screw(3, 16, 5.5, 3);
}
if (piece == "ring")      translate([crank_x0 + crank_t, 0, 0]) at_pivot() ring();
if (piece == "spacer")    translate([bulk_x + bearing_w, 0, 0]) at_pivot() spacer();
if (piece == "washer")    translate([pod_x1, 0, 0]) at_pivot() difference() { cylinder(d = 16, h = arm_gap); translate([0, 0, -1]) cylinder(d = 8.4, h = 4); }
if (piece == "arm")       arm();
if (piece == "bolt")      translate([arm_x0 + arm_t - 5.5, 0, 0]) at_pivot() rotate([180, 0, 0]) translate([0, 0, 0]) bolt(8, bolt_len, m8_head_af, 5.3);
if (piece == "pins")      for (d = drive_angles) translate([arm_x0 + 13, drive_r * cos(d), piv_z + drive_r * sin(d)]) rotate([0, -90, 0]) socket_screw(4, 35, 7, 4);
if (piece == "nyloc")     translate([coupler_nut_x, 0, 0]) at_pivot() nut(m8_nut_af, m8_nut_h, 8);
if (piece == "coupler")   coupler();
// M3 x 3 grub screws: the coupler's lock onto the bolt thread (in the 5 mm hole in the rim),
// and the one in the coupler's hub onto the pot shaft
module grub3() difference() { cylinder(d = 3, h = 3, $fn = 20); translate([0, 0, 2]) cylinder(d = 1.7, h = 2, $fn = 6); }
// v0.7: the nyloc sits on its own washer against bearing 2
if (piece == "nut_washer") translate([bulk_x - arm_gap, 0, 0]) at_pivot() difference() { cylinder(d = 16, h = arm_gap); translate([0, 0, -1]) cylinder(d = 8.4, h = 4); }
if (piece == "potgrub")   translate([potw_x + pot_bushing_len + 1 + (pot_shaft_len - pot_bushing_len - 1) / 2, 3, piv_z]) rotate([-90, 0, 0]) grub3();
if (piece == "cap")       translate([arm_x0 + arm_t - 2, 0, piv_z]) rotate([0, 90, 0]) cap();
// ---- sensor
if (piece == "pot")       { translate([potw_x - 9, 0, 0]) at_pivot() cylinder(d = 17, h = 9, $fn = 40);
                            translate([potw_x, 0, 0]) at_pivot() cylinder(d = 7, h = 7 + 3, $fn = 24);
                            translate([potw_x - 1, 0, 0]) at_pivot() cylinder(d = 6, h = pot_shaft_len + 1, $fn = 24);
                            for (y = [-5, 0, 5]) translate([potw_x - 9, y, piv_z - 8.5 - 6]) cube([1, 1.5, 7]); }
// ---- idle click (under the coupler disc)
if (piece == "click_nut")    translate([click_cx, 0, 12 - m4_nut_h - 0.2]) nut(m4_nut_af, m4_nut_h, 4);
if (piece == "click_screw")  translate([click_cx, 0, 6.5]) rotate([0, 0, 0]) socket_screw(4, 12, 7, 4);
if (piece == "click_spring") translate([click_cx, 0, 12]) helix(8, 1.2, click_z0 + 6 - 12, 5);
if (piece == "click")        translate([click_cx, 0, click_z0]) { click_legs(); translate([-roller_w/2, 0, 13]) rotate([0, 90, 0]) bearing(roller_d, 3, roller_w); }
// ---- afterburner gate (housing under the arm), in the housing's frame
module gate_frame() translate([0, 0, piv_z]) rotate([gate_phi, 0, 0]) children();
if (piece == "gate")       gate_frame() translate([gate_x, gp_base, 0]) rotate([90, 0, 0]) { click_legs(); translate([-roller_w/2, 0, 13]) rotate([0, 90, 0]) bearing(roller_d, 3, roller_w); }
if (piece == "gate_spring") gate_frame() translate([gate_x, gp_seat, 0]) rotate([90, 0, 0]) helix(7.5, 1.1, gp_seat - gp_base + 6, 5);
if (piece == "gate_nut")   gate_frame() translate([gate_x, gp_end - 2 - m4_nut_h - 0.2, 0]) rotate([-90, 0, 0]) nut(m4_nut_af, m4_nut_h, 4);
// v0.7: the gate is a bolt-on insert, 2 x M3 x 16 through its ears into the outer wall
if (piece == "gate_insert") gate_insert();
if (piece == "gate_insert_screws") gate_frame() for (p = gi_scr) translate([pod_x1 + gi_ear[0], p[0], p[1]]) rotate([0, -90, 0]) socket_screw(3, 16, 5.5, 3);
if (piece == "gate_screw") gate_frame() translate([gate_x, gp_end, 0]) rotate([90, 0, 0]) socket_screw(4, 12, 7, 4);
// ---- shell magnets
if (piece == "magnets")    for (p = shell_magnets) translate([pod_x1 - mag_d[1], p[0], p[1]]) rotate([0, 90, 0]) cylinder(d = mag_d[0], h = mag_d[1]);
if (piece == "gate_seat")  gate_frame() translate([gate_x, gp_seat, 0]) rotate([-90, 0, 0]) cylinder(d = 8, h = 3);
if (piece == "gate_pins")  gate_frame() for (z = gate_pin_z) translate([gate_x + 8.2, gp_base - 10.5, z]) rotate([0, -90, 0]) socket_screw(3, 16, 5.5, 3);

// ---- grip head (turns with the lever), in the head frame: arm top centre
module at_head() translate([arm_cx, arm_top[0], piv_z + arm_top[1]]) children();
module on_grip() at_head() translate([head_x1 + 0.5, 0, grip_z]) rotate([0, 90, 0]) children();   // local +Z = world +X
module on_axle(x) at_head() translate([x, 0, grip_z]) rotate([0, 90, 0]) children();
tip = head_x1 + axle_len;                // axle tip face, head frame
// 16 mm button along +Z from the panel face: dome outside, body behind; nut 4 mm in
module button16(panel = 4) {
  cylinder(d = 19, h = 1.2, $fn = 32); translate([0, 0, 1.2]) scale([1, 1, 0.25]) sphere(d = 15, $fn = 24);
  translate([0, 0, -12]) cylinder(d = 16, h = 12, $fn = 32);
  translate([0, 0, -16]) cylinder(d = 13, h = 4, $fn = 24);
  translate([-4, -3, -19.7]) cube([8, 6, 3.7]);
  translate([0, 0, -panel - 4.35]) nut(18.83, 4.35, 16);
}
if (piece == "head")        at_head() head();
if (piece == "btn_trigger") at_head() translate(grip_trigger()) rotate([-90, 0, 0]) button16(4);
if (piece == "btn_thumb")   at_head() translate(grip_thumb()) rotate([0, -90, 0]) button16(4.4);
if (piece == "sleeve")      on_axle(head_x1 - 8) motor_sleeve();
if (piece == "motor")       on_axle(head_x1 - 8) cylinder(d = coin_d, h = coin_h);
// WH148 twist pot, as measured: can 16.4 x 8.7 behind the mounting face (= the axle tip),
// its board 14.8 wide hanging into the tip slot, M7 thread 6.2, shaft 8.2 past it
if (piece == "twist_pot")   on_axle(tip) {
  translate([0, 0, -8.7]) cylinder(d = 16.4, h = 8.2, $fn = 40);
  translate([0, -7.4, -4]) cube([12.6, 14.8, 1.6]);                         // local +X = down: into the slot
  cylinder(d = 7, h = 6.2, $fn = 24); cylinder(d = 6, h = 14.4, $fn = 24);
}
if (piece == "retainer")    { on_axle(tip) retainer();
                              for (s = [-1, 1]) at_head() translate([tip + retainer_t, s * (axle_od + axle_id) / 4, grip_z]) rotate([0, -90, 0]) socket_screw(3, 10, 5.5, 3);
                              on_axle(tip + retainer_t) nut(10, 2, 7); }
if (piece == "twist_springs") on_axle(head_x1) for (a = [180 - 29, 180 + 29])
  rotate([0, 0, a]) translate([spring_r, 0, -grip_groove_d() / 2]) rotate([90, 0, 0]) translate([0, 0, -5.5]) helix(5.4, 1.0, 11, 6);
if (piece == "grip")        on_grip() rotate([0, 0, 90]) grip();
if (piece == "grip_ring")   on_grip() translate([0, 0, -0.3]) grip_ring();
if (piece == "grip_collar") on_grip() translate([0, 0, grip_len() - 6]) grip_collar();
if (piece == "grip_nozzle") on_grip() translate([0, 0, grip_len()]) grip_nozzle();
if (piece == "head_cover")  { at_head() head_cover();
                              for (p = grip_cap_screws()) at_head() translate([head_x0 + 3, p[0], p[1]]) rotate([0, 90, 0]) socket_screw(3, 10, 5.5, 3); }
if (piece == "neckscrews")  at_head() let(n = grip_neck_screws()) {
  translate([0, -n[1][0], n[0]]) rotate([-90, 0, 0]) socket_screw(3, 12, 5.5, 3);
  translate([0, n[1][1], n[0]]) rotate([90, 0, 0]) socket_screw(3, 12, 5.5, 3);
}

// ---- console (static, centred on x = 0). The prototype's electronics on one breadboard
// (one power rail clipped off): Arduino Micro with its USB end 9 mm in from the rear edge,
// the PCF8574 module face down in front of it, the board 2 mm in front of the Pro Micro stops.
bb = [[-22.8, -48.5, con_floor], [45.6, 82.5, 9.05]];      // [min corner, size]
bb_top = bb[0][2] + bb[1][2];
if (piece == "console")     console();
if (piece == "breadboard")  difference() {
  translate(bb[0]) cube(bb[1]);
  translate([-1.5, bb[0][1] - 1, bb_top - 1.5]) cube([3, bb[1][1] + 2, 2]);              // centre channel
  for (x = [-20.5 : 2.54 : 20.5], y = [bb[0][1] + 2 : 2.54 * 3 : bb[0][1] + bb[1][1] - 2]) if (abs(x) > 2)
    translate([x - 0.4, y - 0.4, bb_top - 1]) cube([0.8, 0.8, 2]);
}
uno_y = [-23.3, 25];                                         // Arduino Micro, along Y, USB at +Y
if (piece == "arduino")     {
  translate([-8.9, uno_y[0], bb_top + 3.4]) cube([17.8, uno_y[1] - uno_y[0], 1.6]);
  for (x = [-7.6, 7.6]) translate([x - 1.25, uno_y[0] + 1, bb_top]) cube([2.5, uno_y[1] - uno_y[0] - 2, 3.4]);   // pin headers
  translate([-3.8, uno_y[1] - 4, bb_top + 5]) cube([7.6, 5, 2.6]);                          // micro USB
  translate([-3.5, -3, bb_top + 5]) cube([7, 7, 1]);                                          // ATmega32U4
}
if (piece == "pcf")         {
  translate([-24, -42, bb_top + 2.5]) cube([48, 15.7, 1.6]);
  translate([-6.4, -27.6, bb_top]) cube([12.8, 2.5, 2.5]);                                    // its header, in the board
}
if (piece == "usb_clamp")   { usb_base(); usb_cap();
                              for (p = usb_scr) translate([p[0], p[1], usb_z + usb_cap_t]) rotate([180, 0, 0]) socket_screw(3, 10, 5.5, 3); }
usb_plug = [uno_y[1] - 2, bb_top + 6.3];                   // [y of its tip, z]
if (piece == "usb_cable")   {
  translate([-4.8, usb_plug[0], usb_plug[1] - 2.2]) cube([9.6, 15.7, 4.5]);
  for (seg = [[[0, usb_plug[0] + 15.7, usb_plug[1]], [0, usb_y[0] - 3, usb_z + 1]], [[0, usb_y[0] - 3, usb_z + 1], [0, usb_y[0], usb_z]],
              [[0, usb_y[0], usb_z], [0, con_y1 + 40, usb_z]]])
    hull() for (p = seg) translate(p) sphere(d = usb_cable_d, $fn = 12);
}
// v0.5 button panel (first prototype): 7 buttons, the LED, the ARM toggle and its guard
if (piece == "panel_v05")   panel();
if (piece == "con_btns")    { for (b = con_buttons) place_top() translate([b[0], b[1], panel_t]) button16(panel_t);
                              place_top() translate([led_ps[0], led_ps[1], -6]) { cylinder(d = 5, h = 6 + panel_t); translate([0, 0, 6 + panel_t]) sphere(d = 5, $fn = 16); } }
if (piece == "toggle")      place_top() translate([arm_ps[0], arm_ps[1], 0]) {
  translate([-6.5, -4, -10]) cube([13, 8, 10]);
  cylinder(d = 6, h = panel_t + 9, $fn = 24);
  translate([0, 0, panel_t + 3]) nut(9, 2, 6);
  translate([0, 0, panel_t + 8]) rotate([-22, 0, 0]) cylinder(d1 = 2.5, d2 = 3, h = 12, $fn = 16);
}
if (piece == "guard")       place_top() translate([arm_ps[0], arm_ps[1], panel_t]) guard();
if (piece == "panel_lid")   panel_lid();
if (piece == "panel_screws") for (b = panel_bosses) let(p = pworld(b)) translate([p[0], p[1], p[2] + panel_t / cos(theta)]) rotate([180, 0, 0]) socket_screw(3, 10, 5.5, 3);

// ---- join, lids, feet. The sides themselves (side_r, side_l) are put together by build_anim.py.
if (piece == "join")        for (m = [0, 1]) mirror([m, 0, 0]) for (h = joint_holes) translate([con_x - con_wall, h[0], h[1]]) rotate([0, -90, 0]) {
  socket_screw(4, 12, 7, 4); translate([0, 0, 7]) nut(m4_nut_af, m4_nut_h, 4); }
if (piece == "lid_r")       { pod_lid(); for (b = lid_bosses) translate([b[0], b[1], pod_lid_z + 4]) rotate([180, 0, 0]) socket_screw(3, 12, 5.5, 3); }
if (piece == "lid_nuts")    for (b = lid_bosses) translate([b[0], b[1], pod_lid_z - lid_nut_cover - 2.4]) nut(5.5, 2.4, 3);   // 2026-10-26: captive, in the wall blocks
if (piece == "lid_l")       mirror([1, 0, 0]) { pod_lid(); for (b = lid_bosses) translate([b[0], b[1], pod_lid_z + 4]) rotate([180, 0, 0]) socket_screw(3, 12, 5.5, 3); }
if (piece == "feet")        for (p = concat([[-60, -55], [60, -55], [-60, 60], [60, 60]],
                                            [for (m = [-1, 1], q = [[100, -70], [100, 70], [165, -60], [165, 60]]) [m * q[0], q[1]]]))
  translate([p[0], p[1], -3]) cylinder(d = 10, h = 3.5, $fn = 24);

// ---- v0.6 shell (full build), in place
if (piece == "shell_bridge")  bridge();
if (piece == "shell_cheek_r") cheek_right();
if (piece == "shell_cheek_l") cheek_left();
if (piece == "shell_details") shell_details(0, "all");
if (piece == "nacelle_r")     nacelle();
if (piece == "nacelle_l")     mirror([1, 0, 0]) nacelle();
if (piece == "clamps")        for (m = [0, 1]) mirror([m, 0, 0]) translate([pod_x1 + 22, 0, 0]) {   // a screw clamp over each desk ear
  translate([-6, -34, -32]) cube([12, 8, ear_t + 40]);
  translate([-6, -34, ear_t + 2]) cube([12, 40, 6]); translate([-6, -34, -32]) cube([12, 40, 6]);
  translate([0, 0, -26]) cylinder(d = 8, h = 26, $fn = 16); translate([0, 0, ear_t]) cylinder(d = 14, h = 2, $fn = 24); }

// dimensions for the viewer (build_anim.py reads these echoes)
if (piece == "dims") {
  echo(str("DIM piv_z ", piv_z));        echo(str("DIM roller_r ", roller_r));
  echo(str("DIM lever_back ", lever_back)); echo(str("DIM lever_fwd ", lever_fwd));
  echo(str("DIM gate_phi ", gate_phi));
  for (s = [-1, 1]) let(n = s < 0 ? "t" : "b") {
    echo(str("DIM y_spring_", n, " ", s * u_spring(s)));
    echo(str("DIM y_seat_", n, " ", s * u_seat(s)));
  }
  cube(1);
}
