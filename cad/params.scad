// PodWheel v0.4 - shared parameters (all dimensions in mm)
// Axes: X = right, Y = forward (away from the pilot), Z = up. Desk at Z = 0.
// The model is symmetric: everything is drawn for the RIGHT side and mirrored.

$fn = 64;
tol = 0.2;

// ---------------------------------------------------------- bought parts --
bearing_od   = 22;      // 608 skate bearing
bearing_w    = 7;
bolt_d       = 8;       // M8 x 80 pivot bolt (DIN 931, partial thread)
bolt_len     = 80;
m8_head_af   = 12.78;   // measured on the bolt bought (2026-10-22); DIN 931 nominal 13
m8_head_fit  = 0.15;   // arm hex pocket = 12.93 AF, snug (the nyloc pulls the head in): 13.3 let the bolt
                       // turn a little before catching (right lever, 2026-10-22)
m8_nut_af    = 13;
m8_nut_h     = 8;       // nyloc

pot_bushing_d = 7;      // 16 mm "B10K" pot (WH148), M7 bushing
pot_shaft_d   = 6;
pot_shaft_len = 15;     // from the mounting face, bushing included (WH148 L15)
pot_bushing_len = 7;    // threaded part of the bushing

btn_d        = 16;      // 16 mm momentary push button (all buttons)
led_d        = 5;

m3_pilot  = 2.6;  m3_clear = 3.4;
m3_insert_d = 4.9;  m3_insert_l = 4.0;   // M3 x 4 heat-set insert, 5.4 OD (hole ~0.5 under the OD; use the maker's size if given): clamp screws never thread into the print
m4_pilot  = 3.7;  m4_clear = 4.4;  m4_nut_af = 7.2;  m4_nut_h = 3.2;
// m4_pilot: prints ~3.5 (holes come out ~0.2 small); a printed 3.3 measured 3.1
// and an M4 needed it drilled to 3.5 (crank, 2026-10-19)
m5_clear  = 5.4;  m5_nut_af = 8.1;  m5_nut_h = 4.2;

// Printed fits, measured on the test piece (cad/test_fit.scad), A1 + PETG HF, 2026-10-18
bearing_fit   = 0.30;   // 608 pocket = 22.30: firm push, comes out again (22.15 needed force)
bolt_fit      = 0.20;   // M8 hole in the arm and coupler = 8.2: slight friction, no play
pot_shaft_fit = 0.10;   // PETG pot socket = 6.1 (5.9 knurled shaft): 6.0 very hard, 6.2 soft friction; grub still fitted

// ------------------------------------------------------------- levers ------
lever_fwd  = 50;        // degrees to the front hard stop
lever_gate = 40;        // afterburner gate: thrust 0..40, afterburner 40..50
lever_back = 15;        // degrees of brake travel - must stay < lever_gate

piv_y = 0;  piv_z = 60; // pivot axis (along X)

// side pod (right one; the left is mirrored)
pod_x0 = 78;  pod_x1 = 185;
pod_y  = 170;           // depth
pod_h  = 100;
pod_lid_z = 88;         // lid top plate height (the lid screws' columns end here)
pod_split_z = 50;       // v0.7: front, back and console-side walls split here (the panel line):
                        // their upper part belongs to the lid, so the pivot is open from the side
                        // while you assemble. The outer wall (bearing 1, stops) stays whole.
pod_lip = 3;            // the body's inner half-wall rises this far above the split, the lid sits over it
pod_wall  = 4;
outer_wall = 10;        // outer wall carries bearing 1
bulk_x  = 140;          // bulkhead inboard face (bearing 2), 10 thick
potw_x  = 100;          // pot wall inboard face, 3 thick

// lever arm (a flat plate, outside the pod)
arm_gap = 1.6;          // M8 washer between arm and pod
arm_t   = 18;
arm_x0  = pod_x1 + arm_gap;
arm_cx  = arm_x0 + arm_t/2;
arm_eye_r   = 30;
arm_elbow   = [-24, 80];   // [y, z] from the pivot
arm_elbow_r = 18;
// wire exit radius (arm inner face -> pod outer-wall arc slot, d8). The slot's top is
// at piv_z + wire_r + 4: at 24 it touched the rim (pod_lid_z) and printed a torn
// 0 mm skin (right pod, 2026-10-19); 20 leaves a 4 mm roof.
wire_r = 20;
arm_top     = [-10, 150];  // top flat (head sits on it)
arm_top_w   = 34;
peg_d   = 20;              // head socket peg
peg_len = 29;

// pivot coupler (inside the pod, links the bolt to the pot)
// v0.7 (2026-10-22): the nyloc no longer sits in the coupler. It clamps the stack on its own,
// with a washer, against bearing 2. Before, the coupler was in the clamp and its angle (and so
// the click notch) was wherever the nyloc stopped: the right pod had no click (2026-10-21).
// 2026-10-24: the coupler's grubs (in PETG) stripped and it slipped on the bolt under the click.
// Now it slides on over the tightened nyloc: a 12-point pocket takes the nut every 30 deg. Set the
// angle by tightening the nyloc further (at most 30 deg = 0.1 mm), never by loosening it.
// The coupler doesn't clamp anything; the pot (out of its wall to set it) holds it on.
coupler_x0 = 112;  coupler_disc_x0 = 120;   // disc: 120..coupler_x1. coupler_x0 = magnet face (AS5600); the pot coupler starts just past the pot bushing
coupler_x1 = 130;                           // disc end: 0.4 short of the nyloc
coupler_disc_d = 40;
coupler_cap_x1 = bulk_x - arm_gap - 1;      // nyloc cap: from the disc over the nyloc to 1 mm short of its washer (137.4)
coupler_cap_d  = 25;                        // cap end; a 45 deg cone from the disc (prints cap down, no support)
// Hard stops: the two M4 drive pins (arm -> crank plate) end their travel in
// the arc slots of the 10 mm outer wall. The load goes straight from the arm
// into the wall, never through the bolt thread or the pot coupler.
drive_slot_w = 4.4;     // M4 pin + 0.4: the lever stops within ~0.5 deg of lever_fwd / lever_back
coupler_nut_x  = bulk_x - arm_gap - m8_nut_h;   // nyloc 130.4..138.4, then an M8 washer onto bearing 2's inner race
coupler_lock_x = (coupler_disc_x0 + coupler_x1) / 2;   // no lock screws since 2026-10-24; kept for marketing/ and docs/guide/hw.scad
coupler_grip_af = 17.3; // hex on the small end (inside its old d20): hold it while the pot grub goes in
click_x = (coupler_disc_x0 + coupler_x1) / 2;          // idle click under the disc's V-notch
// V-notch: a square this size turned 45 deg. 2.6 (3.7 wide) only let the 10 mm roller drop 0.35 mm,
// on its edges: no real click (2026-10-23). 5.2 (7.4 wide, 3.7 deep): the roller sits on both
// 45 deg flanks, 1.6 mm up, and breaks out at about the spring force.
click_notch = 5.2;
// plunger legs (idle click and gate): the plunger was guided over ~8 mm only and tipped when the
// disc / cam pushed its roller sideways, then stuck and snapped (2026-10-23). Two legs at the ends
// of its 16 mm side run 6.5 mm further back, either side of the seat (10.4). Idle: guided over ~13
// instead of ~7.6, legs 3.5 above the pillar. Gate: 0.9 mm short of the bore's end at full lift.
click_leg = 6.5;  click_leg_gap = 11.2;

// Lever sensor: "pot" (16 mm pot) or "as5600" (magnetic encoder, diametric magnet in the coupler)
lever_sensor = "pot";
magnet_d = 6;  magnet_h = 2.5;            // the 6 x 2.5 mm magnet sold with AS5600 boards
as5600_pcb = [23.45, 23.45, 1.18];        // [w, h, t] measured 23.45 x 22.93 x 1.18 (2026-12-11); squared to the long side so it drops in either way round
as5600_gap = 1.5;                         // chip top -> magnet face (datasheet: 0.5 .. 3 mm)
sensor_plate_screw_y = 19;                // 2 x M3 into the pot wall

// Friction mode (optional): swap the M8 washer between arm and pod for this
// TPU ring and take the thrust spring out. Thrust then stays where you leave
// it; the brake still springs back to idle. Tighten the coupler to add friction.
friction_ring = [23, 34, 2.0];            // [id, od, t]: clears the 608 (22) and the drive pins (r 22)

// Desk mount: an ear at the foot of each pod's outer wall, under the arm.
// M6 bolt / wood screw through the slot, or a C-clamp on the flat.
ear_len = 32;  ear_w = 44;  ear_t = 8;  ear_gusset_h = 22;

// ---------------------------------------------------------- grip head ------
head_x0 = -24;  head_x1 = 16;   // along X, relative to the arm centre (+X = grip side)
head_d  = 56;
grip_z  = 42;                   // grip axis above the arm top
axle_od = 26.5;                 // v0.7: 25 -> 26.5, room for the twist pot's board in the tip slot
axle_id = 17.6;
axle_len = 85;
grip_od = 36;                  // over the ridges
// v0.8 grip (2026-10-24): light and soft, and it grips for twisting. The user found the solid 4.45 mm
// TPU wall heavy and hard, its shallow rings didn't help a twist, and the grip didn't come back to
// centre (mostly the twist pot's own drag, kept for now). A thin tube with 16 axial ridges
// (grooves 2.7 mm deep); inside it touches the axle on 8 narrow ribs only (TPU grabs where it rubs).
grip_root_d  = 30.6;           // tube under the ridges: 1.1 mm of TPU over the bore relief, 1.7 over the ribs
grip_ridges  = 16;  grip_ridge_w = 2.4;
grip_bore_ribs = 8;  grip_bore_rib_w = 2.5;  grip_bore_relief = 0.6;   // ribs at the bore's size, 0.6 relief between
spring_r   = 16.5;             // v0.7: groove clears the thicker axle
spring_w   = 6;
spring_arc = 100;
tab_w      = 4;
// The retainer is screwed to the axle tip BEFORE the grip slides on over the axle, so it must pass
// the grip's axle bore (axle_od + 0.6). At 31 it could not: the grip didn't go on (2026-10-24).
// Now the axle's size; the 2 screw heads (5.5 at r 11) stand 0.2 proud of the bore and squeeze
// past the TPU, then sit free in the grip's pocket (retainer_pocket_d).
retainer_d = axle_od;
retainer_pocket_d = 31.8;      // in the grip, past the axle tip: retainer + screw heads
retainer_t = 3;
// 2026-10-24: the M3 x 3 grub threaded straight into the TPU grip: TPU strips and gives under the
// grub, the grip slipped on the pot shaft and pulled off it. A PETG hub now holds the shaft and the
// grub (as in the coupler); its hex sits in a pocket at the grip's closed end, put in from the bore.
hub_af = 16;  hub_l = 10;
// The twist springs (10.9 long) had 12.4 per side in the groove: 1.5 mm loose each way, so no
// centring force for +-5 deg around idle. Shims behind each spring at the groove ends take up the
// gap and preload them; the set gives 3 thicknesses to try (gap only / +1 / +2 mm preload).
twist_shims = [1.5, 2.5, 3.5];

// ------------------------------------------------------------- console -----
con_x  = 78;            // half width (meets the pods)
con_y0 = -75;  con_y1 = 75;
con_front_h = 42;  con_rear_h = 86;
con_wall = 3;  con_floor = 3;  panel_t = 3;
arm_bush_d = 6.6;       // ARM toggle bushing hole: MTS-102 type, M6 x 0.75 bushing

// ------------------------------------------------ lever return (v0.3) ------
// Each lever is pulled back to idle by two captive, pre-loaded springs acting
// on a crank plate. The arm drives the plate through two M4 drive pins, so no
// spring load ever goes through the pivot bolt's thread.
//   thrust side (-Y): light spring  -> easy to hold forward
//   brake side  (+Y): stiff spring  -> brake pushes back hard
// A spring-loaded roller in a V-notch on the coupler gives the idle click.
crank_x0 = 168.5;  crank_t = 6;    // crank plate, in the bay between bulkhead and outer wall
// roller collar (2026-10-29, was 8): < roller_d so it clears the plunger faces; the root cone stays
// 1.5 mm off the spacer's 22 mm flange (roller_r - crank_root_d/2 - 11)
crank_collar_d = 9.2;  crank_root_d = 15;
// v0.7 (2026-10-23): the crank is clamped by the nyloc in the bolt stack, inner race 2 | spacer
// (22 mm flange on the crank) | crank | ring | inner race 1, so it sits square to the bolt, 0.5 mm
// off the outer wall top and bottom. The 2 drive pins only slide through it (plain holes): they
// turn it and are the hard stops, but no longer set where it sits. Threaded into it, they pushed
// its bottom off the wall (both pins are below the axis) and its top rocked.
crank_hole = bolt_d + 0.4;
crank_pin_hole = 4.2;   // drive pins: prints ~4.0, a snug slide on the M4 (4.4 clear left ~0.3 play = a dead zone at idle, 2026-10-23)
spacer_len = crank_x0 - bulk_x - bearing_w;                 // 21.5: bearing 2 -> crank
spacer_flange = [22, 2.5];                                  // [d, h] at the crank end
// 3.5: crank -> bearing 1, in the outer wall's 16 mm hole. Loose, it goes in before the crank (a
// dab of grease holds it on the bearing): fixed to the crank it would stand 3.5 proud and the
// crank could not be lowered past the full-height outer wall. 14.6 so it hangs at most 0.7 low
// in the hole (the bolt's tip lifts it), 12 for its last 0.5 mm: only the inner race.
ring_len   = pod_x1 - bearing_w - crank_x0 - crank_t;
ring_d     = 14.6;
roller_r = 20;                     // crank roller (623 bearing) radius below the pivot
roller_d = 10;  roller_w = 4;      // 623ZZ: 3 x 10 x 4
drive_r  = 22;                     // M4 drive pins, arm -> crank plate (heads hide under the cap)
drive_angles = [-45, -135];        // in the YZ plane, 0 = +Y
tube_x   = 158;                    // spring tubes (along Y), axis x
tube_z   = piv_z - roller_r;       // ... and height = roller height at idle
// sliders: holes print 0.2-0.3 small (608 needed 22.30, a 3.3 pilot came out 3.1), so a
// sliding fit gets 0.3 per side on paper (2026-10-19; was 0.2: almost nothing after printing)
tube_bore = 11.0;  tube_wall = 2.2;   // outside stays 15.4; brake spring is 10.0 OD
face_gap  = roller_d/2 + 0.1;      // plunger face distance from the roller centre at idle
// [neck length, spring free length, travel] per side
// Amazon springs (uxcell), tuned by force rather than rate: preload = target idle force / measured
// rate (kitchen scale: grams / 102 / mm pressed). Targets from the original Tevema springs:
// thrust 11.5 N at idle / 43.5 N at full thrust, brake 35.6 N / 69 N. Check: free length - preload
// - travel >= solid length + 1 (thrust travel 15.3, brake 5.2).
// (Original: Tevema D11975 1.0 x 9 OD x 36, 2.09 N/mm and D12347Q 1.4 x 10 OD x 34.4, 6.48 N/mm, both 5.5 preload.)
thrust_spring = [16, 35.5, roller_r * sin(lever_fwd)];  // uxcell 1.0 wire, 9 OD x 35 (35.5 measured), 304 SS, 2.07 N/mm measured (2026-12-12), 9 coils: solid ~9.5
brake_spring  = [ 8, 34.75, roller_r * sin(15)];  // uxcell 1.2 wire, 10 OD x 35 (34.75 measured), spring steel (black), 3.41 N/mm measured (2026-12-12), 10 coils: solid ~12
thrust_preload = 6.5;   // tube geometry (35.5 - 6.5 = the 35 - 6 the printed pods have); the thin seat below takes 1 mm off
thrust_seat_t  = 2;     // thrust seat (std 3): real preload 6.5 - 1 = 5.5 -> 2.07 x 5.5 = 11.4 N idle, 43 N full, 14 mm long at full (solid ~9.5)
brake_preload  = 6.75;  // tube geometry (34.75 - 6.75 = the 35 - 7 the printed pods have). Real preload comes from the
                        // M5 screw: ~3.6 mm (4.5 turns) past touching the seat -> 10.4 mm, 35.5 N idle, 53 N full (softer than the 69 target)

// ------------------------------------------------ afterburner gate ---------
// A spring-loaded 623 roller (a second click plunger) sits in a housing on
// the outside of the pod, below and in front of the pivot, and presses on the
// edge of the arm's eye. The eye is relieved where the roller sits during
// brake and thrust, so it doesn't touch. At the gate a steep step lifts the
// roller: that is the wall you push through. Past it a gentle rise keeps
// pushing the lever back to the gate. The thrust spring then takes it to idle.
gate_phi    = -30;      // housing direction from the pivot, deg (0 = +Y front, -90 = down)
gate_r_stop = 29.2;     // roller surface at its stop (radius from the pivot)
gate_relief = 28.5;     // eye radius under the roller during brake + thrust
gate_step   = 30.8;     // eye radius right after the gate
gate_top    = 32.0;     // eye radius at the front hard stop (gives ~3.6 N pull-back in the afterburner zone)
gate_rise   = 4;        // degrees over which the step climbs (steep = crisp wall)
gate_cam_w  = 11;       // cam width along X, from the arm's inner face
// [free length, preload]. Target ~31 N at the wall (preload) and ~57 N at the stop (+2.5 mm): set preload
// to 31 / measured rate, keeping free length - preload - 2.5 >= solid length + 0.5.
// (Original: Tevema D12098E 1.1 x 7.5 OD x 16, 10.35 N/mm, [16, 3].)
gate_spring = [16, 3.2];  // uxcell 1.2 wire, 8 OD x 15 (16 measured), 8.15 N/mm measured (2026-12-12), 6 coils: solid ~7.2. [free, preload]:
                          // 16 - 3.2 = the 15 - 2.2 pocket the printed inserts have; the thicker gate seat adds 0.6
gate_seat_t = 3.6;        // gate seat (std 3): preload 3.8 -> 31 N idle, 51 N at the stop (target 57), 9.7 long there
piston_len = 14;
// plunger body (2026-10-31, was a d 6 neck with a sharp corner): the left thrust plunger snapped at the
// root of its neck, against the head. The roller climbs its arc, so at the 45-50 deg stop it pushes
// 5.9-7.1 mm above the axis: a bending moment of ~0.25 N.m at the root, which prints standing
// (layers across it) -> ~25-33 MPa across the layers with the corner, PETG's layer bond.
// The neck had no job (idle: it sits in the empty travel gap; pushed: it enters bore the piston
// already slid through), so the plunger is now one cylinder at the piston's d 10.4 from head to tail
// (user's call): ~2.7 MPa, and guided over its whole length in the bore. r 0.7 fillet into the head:
// 10.41 wide 0.6 mm behind the head, so it clears the tube mouth at full travel (0.6 gap, bore 11),
// and its 5.9 outer radius stays inside the head (bottom edge 6 below the axis).
plunger_neck_d = tube_bore - 0.6;  plunger_fillet = 0.7;

// haptics: 6 x 12 mm ERM vibration motor in a sleeve inside each grip axle
motor_type = "coin";                       // "coin" (10 x 2.7 mm flat) or "erm" (6 x 12 mm cylinder)
motor_d = 6;  motor_l = 12;  motor_weight_d = 10;
coin_d = 10;  coin_h = 2.0;   // 10 x 2 mm coin motors (BOM: 10 x 2.7)

// ------------------------------------------------- cosmetic skin (skin.scad) --
// Bolt-on shells in the Episode I podracer style. None of them carries a load
// or touches a mechanism; each holds with M3 screws and can come off for
// service. Hole positions below are shared with body.scad.
skin_fairing_h  = 34;     // pod fairing skirt height above the pod rim (pod_lid_z)
skin_fairing_in = 16;     // how far the fairing top steps in from the pod outline (31 deg slope)
skin_wall       = 2.4;
skin_pod_holes_x = [98, 142];   // pod front/back armour plates
skin_pod_holes_z = [18, 70];
// v0.6 shell (shell.scad): outer nacelles held on by magnets in their rails
mag_d = [10, 3];                // neodymium disc [d, t]
shell_magnets = [[-52, 8], [-36, 8]]; // [y, z] on the pod's outer face (x = pod_x1); pilot side only:
                                       // the afterburner gate housing fills the +y side under the arm
skin_con_hole_x = 40;           // console front armour plate
skin_con_hole_z = 21;
skin_esc        = 21;           // square button escutcheon
skin_hood_hole_x = 24;          // display hood screws, in its brow (far) wall
skin_hood_hole_s = 26.6;        //   ... this far up the panel from the bezel centre
