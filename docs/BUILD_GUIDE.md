# ARC-1 v0.6: the complete build, A to Z

One document, in the order you actually do things, from the parts order to
your first race. The detailed references stay where they are and are linked
where you need them: [BOM.md](BOM.md) (what to buy), [WIRING.md](WIRING.md)
(every wire), [CONTROL_MAPPING.md](CONTROL_MAPPING.md) (what each control does
in the game), [ASSEMBLY.md](ASSEMBLY.md) (the same steps with more background).

> **Status.** v0.6 has been checked in CAD and in the digital twin, not yet
> built. Where a step depends on a fit nobody has tested yet it says
> **(test fit)**: check it before you glue or force anything. The first
> prototype is built and flies in Galactic Racer.

| | Phase | Time |
|---|---|---|
| A | Before you start | 15 min |
| B | Order the parts | 1–7 days delivery |
| C | Print | ~6 days of printer time |
| D | Bench-test the electronics | 1 h |
| E | Build the two pods | 3 h |
| F | Build the two grips | 2 h |
| G | Build the console | 1 h |
| H | Join, wire, flash, calibrate | 2 h |
| I | Build and fit the shell | 3 h + paint drying |
| J | Mount it and race | 30 min |
| K | Troubleshooting and maintenance | |

---

## A. Before you start

**Tools**
- Soldering iron, solder, side cutters, wire stripper, multimeter
- Hex keys 1.5, 2, 2.5, 3, 4 mm; small Phillips screwdriver; a 7 mm spanner and flat pliers
  (the M8 bolt head and nyloc, and the M5 nuts, sit in printed hex pockets: no big spanners)
- Drill bits 3.5, 4.5 and 8 mm, turned by hand to clean holes (no drill needed)
- A deburring tool or craft knife, fine sandpaper (240 / 400)
- CA glue (superglue) and a few cotton buds
- A 3D printer with at least a **220 × 220 mm** bed (the bridge uses all of it)
- A computer with the [Arduino IDE](https://www.arduino.cc/en/software)

**Get the files.** Install [OpenSCAD](https://openscad.org) and run
`tools/export_stl.sh` (on Windows, in Git Bash, with
`OPENSCAD="/c/Program Files/OpenSCAD/openscad.com"`). Every part lands in
`stl/`. If you change anything in `cad/`, re-check: `python tools/check_stl.py`
(size, watertight, flat base, edges printed over nothing) and
`python tools/fastener_check.py` (every screw against the assembled parts).

**Mirrored parts.** Many parts come as `_right` / `_left`. The right side is
the one under your right hand. Keep the two sets in two boxes from the start.

---

## B. Order the parts

Everything is in [BOM.md](BOM.md), grouped by Swiss shop. Two things to
order first because they take longest: the **springs** and the **damping
grease**.

Before you order, decide two options:
- **Sensors:** pots (default, cheaper) or AS5600 magnetic encoders for the levers.
- **Friction mode:** springs on both sides (default) or a thrust that stays
  where you leave it (one TPU ring per lever, leave out the thrust springs).

---

## C. Print

**Or have it printed.** `python tools/print_order.py` packs every part into
`build/PodWheel_v06_print_order.zip`: one folder per material and colour, and a
sheet (`print_order.csv`, `README.md`) with the quantity, walls, infill and
orientation of each part, plus the notes a service needs. Swiss services with
an instant online quote: [11d.ch](https://11d.ch) (400 mm printers, PLA / PETG /
TPU in many colours, walls and infill selectable) and
[3DMuscio](https://3dmuscio.com) (priced by weight, quantity discount). Ask
both for a quote; then skip to C3 when the parts arrive.

**Or print it yourself.** Every part fits a 256 mm bed (a Bambu Lab A1 is
enough, nothing to split). Print one pod and one arm first and do the test
fits in C3 before printing the rest. The first prototype is about 60–80 h of
printing on an A1.

### C1. Slicer settings

| Material | Parts | Walls | Infill | Notes |
|---|---|---|---|---|
| **PETG** (grey) | pods, arms, couplers, cranks, plungers, seats, grip heads, retainers | 4 | 30 % | arms: **5 walls, 40 %**; pods: 100 % around the drive-pin slots (a modifier); cranks: 100 % around the pin holes |
| **PETG** (bone / sand) | the 2 arms, if you want the concept's colour | 5 | 40 % | same part, another colour |
| **TPU 95A** (black) | the 2 grips (and the optional friction rings) | 3 | 20 % | slow, 20–25 mm/s |
| **PLA** (blue) | shell bridge, cheeks, nacelles | 3 | 10 % (nacelles **8 %**) | brim on the cheeks |
| **PLA** (other colours) | roof plate, bezel, screen insert, guard, surrounds, knobs, links, grip ring / collar / nozzle, arm caps, head covers, console lid | 3 | 20 % | |

0.2 mm layers everywhere, 0.4 mm nozzle. Every STL is already in its print
orientation. A few parts need **tree support** (the grip heads and the pod lids): on a Bambu A1, `python tools/bambu_plates.py` builds ready plates
in `build/plates/` with the supports, brims, walls and infill set per part.

### C2. What to print (v0.6)

Tick them off as they come off the bed.

**Mechanism (PETG unless noted)**
- [ ] `pod_right`, `pod_left`
- [ ] `pod_lid_right`, `pod_lid_left` (PLA or PETG): v0.7, they carry the upper half of the pod walls
- [ ] `gate_insert_right`, `gate_insert_left` (PETG, on the pod's plate)
- [ ] `bulkhead_x2` (2, PETG, on the pod's plate): v0.7, the inner wall with bearing 2 is its own part
- [ ] `arm_right`, `arm_left`
- [ ] `coupler_right`, `coupler_left` (or the `coupler_as5600_*` for AS5600)
- [ ] `crank_right`, `crank_left`
- [ ] `spacer_x2` (print 2): v0.7, 21.5 mm (the old one was 31)
- [ ] `crank_ring_x2` (print 2): v0.7, between the crank plate and the outer bearing
- [ ] `plunger_thrust_x2`, `plunger_brake_x2` (2 each)
- [ ] `spring_seat_x8` (8), `click_legs_x4` (4)
- [ ] `grip_head_right`, `grip_head_left`
- [ ] `grip_retainer_x2` (2), `motor_sleeve_x2` (2)
- [ ] `grip_right`, `grip_left` (**TPU**)
- [ ] `console` (PLA or PETG), `console_lid` (PLA)
- [ ] `arm_cap_x2`, `grip_head_cover_right` + `_left` (silver PLA, 2 each)
- [ ] *AS5600 only:* `as5600_plate_x2` · *friction mode only:* `friction_ring_x2` (TPU)

**Shell (PLA)**
- [ ] `shell_bridge` (blue) – the longest print, ~1 day
- [ ] `shell_cheek_right`, `shell_cheek_left` (blue, brim)
- [ ] `shell_nacelle_right`, `shell_nacelle_left` (blue, 8 %)
- [ ] `shell_roof_plate` (grey)
- [ ] `shell_bezel` (silver), `shell_screen_insert` (black)
- [ ] `shell_arm_guard` (red)
- [ ] `shell_surround_sq_x5`: 4 orange + 1 red
- [ ] `shell_surround_rd_x2`: 2 blue
- [ ] `shell_knob_x2` (black, 2), `shell_link_x4` (any colour, 4)
- [ ] `grip_ring_x2` (red, 2), `grip_collar_x2` (silver, 2), `grip_nozzle_x2` (silver, 2)

**Light build (no shell):** print `console_panel` (the button panel) and the
red `shell_arm_guard` instead of `console_lid` and the shell parts; see phase G.

Do **not** print `bluejet_cover_*` (v0.5 parts, they only export with
`SKIN_V05=1`).

### C3. Clean-up and test fits

Do this for every printed part before assembly; it saves most of the
frustration later.
1. Remove the brim and any stringing; deburr every edge that will touch
   another part.
2. **Holes.** Run a drill bit through by hand: 3.5 mm through every M3
   clearance hole, 4.5 mm through every M4 one. Leave the M3 *pilot* holes
   (where a screw cuts its own thread) alone.
3. **Bearings (test fit).** A 608 must press into each pod's outer wall and
   bulkhead with firm thumb pressure. Too tight: sand the bore lightly. Too
   loose: a drop of CA on the outer ring when you fit it.
4. **Grip ring / collar (test fit).** They should slide over the grip's
   flanges with a light push (0.25 mm clearance). Don't glue yet.

---

## D. Bench-test the electronics (before building anything)

Flash and test the board on the bench first. A dead button is much easier
to find now than inside a closed pod.

1. **Arduino IDE.** *File → Preferences → Additional boards manager URLs*:
   `https://raw.githubusercontent.com/dmadison/ArduinoXInput_Boards/master/package_dmadison_xinput_index.json`.
   *Boards Manager*: install **XInput AVR Boards**. *Library Manager*:
   install **XInput** by David Madison.
2. Open `firmware/PodWheel/PodWheel.ino`. In `config.h` check:
   `ARM_IS_TOGGLE = true` (the v0.6 toggle), `PCF_ADDR` (0x38 for a
   PCF8574**A**T module, 0x20 for a plain PCF8574T).
3. Select the ordinary **Arduino Leonardo** board and upload. Open the Serial
   Monitor at 115200: you see raw values, angles and buttons.
4. Wire the PCF8574 module to the board on a breadboard (VCC 5 V, GND, SDA
   pin 2, SCL pin 3) and touch each P0–P7 input to GND: each button bit must
   flip in the monitor. Touch a pot's wiper to a pin A1–A4: the value moves.
5. Tick it off: board OK, PCF OK, all 4 pots OK, all 12 buttons OK, toggle
   OK, both motors buzz (from the motor driver on the stripboard, see
   [WIRING.md](WIRING.md)).

---

## E. Build the two pods (do one completely, then mirror it)

```
 outside                                                                      inside
 [cap][arm|bolt head] washer [608|outer wall] ring [crank plate] spacer [608|bulkhead] washer nyloc [coupler over the nyloc] … [pot / AS5600]
                    └── 2 × M4 drive pins ──┘
```

1. **Bearings.** Press one 608 into the outer wall from outside, and one into
   the loose bulkhead on the bench (the pocket on its inboard face). Both flush.
   Keep the bulkhead out of the pod until step 5: the springs and the crank
   go in more easily without it.
   **Don't swap them:** soft = longer, thinner wire (1.0) = back tube; stiff =
   shorter, thicker wire (1.4) = front tube. Swapped, the stiff spring goes
   solid after ~5° and the lever never reaches the gate.
2. **Damping grease.** Coat the thrust and brake pistons with the heavy
   damping grease (~350 Pa·s). Without it a released lever slams through
   idle into the brake stop.
3. **Return springs.** Each tube takes, from the middle out: plunger, spring,
   seat. Thrust tube (pilot side): the long-neck plunger (T on its head) and
   the soft 36 mm spring. Brake tube (front): the short-neck plunger (B) and
   the stiff 34.4 mm spring. Push each plunger in until its peg hole shows in
   the slot and turn the M3 × 10 peg in until its head just touches the tube,
   then one turn back. Never force it: plungers without a letter (printed
   before 2026-10-22) have a half-depth hole, so stop when it gets tight. Drop an M5 nut into the slot on top of
   the end of each tube (a corner down, it drops into its hex) and turn the
   preload screw in from outside, through the nut, until it touches the seat
   (M5 × 25 at the back, M5 × 35 at the front). The back (thrust) screw goes
   through a `preload_stop` sleeve first (plate 29): screwed fully in, the
   sleeve lands on the pod 1.5 mm past the design preload, the most the thrust
   spring takes before it goes solid at the front stop.
4. *(AS5600 only)* Screw the plate to the pot wall (2 × M3 × 10) and drop the
   board in its pocket, chip towards the coupler.
5. **Crank plate.** First the **ring**: a dab of grease on one face, then
   stick it inside the outer wall's round hole onto the bearing's inner ring,
   centred (look through the bearing from outside). 623 roller on an M3 × 16,
   screwed into the plate from the roller side (no nut) until the roller sits
   on the small boss and still spins. Nothing else may stick out of the
   plate's outer face: it runs 0.5 mm from the wall. Drop it into the bay a millimetre away
   from the wall (the ring stands 0.5 mm proud), roller down between the two
   plunger heads, then push it out against the ring.
   Then the **bulkhead**: two M3 nuts into the slots in its foot, slide it down
   between the two rails (bearing towards the pot), and turn 2 × M3 × 10 up
   through the floor into the nuts, a few turns only. Drop the spacer in
   between the crank plate and the bulkhead bearing, flange against the plate.
6. **Afterburner gate (before the lever: the arm's cam covers the insert's
   open end).** Load the gate insert on the bench: M4 nut into the slot at its
   outer end; 623 roller on an M3 × 10 through both cheeks of a click plunger
   (no nut), head on the +X side. From the insert's open (inner) end: a seat,
   the gate spring, then the plunger, base first, the axle head running in the
   side slot. Push it in past the two small holes and screw in the two M3 × 16
   stop pins from the outer side; let go and it rests on them. M4 × 12 in from
   the outer end all the way (that is the designed preload). Then the insert
   onto the outer wall below the pivot: its two pegs into the two holes,
   2 × M3 × 16 through its ears into the wall.
7. **Pivot.** M8 × 80 bolt head into the hex pocket on the arm's outer face.
   From outside, slide arm + bolt through the M8 washer, the outer bearing,
   the ring, the crank plate, the spacer and the inner bearing. Fit the two
   M4 × 35 drive pins (8.8 steel, not stainless) through the arm, the arc
   slots and the snug plain holes in the crank plate. Nothing to screw: they only
   turn the plate, so they can't push it off the wall. The nyloc (step 9)
   clamps the plate between the ring and the spacer.
   Now tighten the two bulkhead screws under the pod: the bolt holds the two
   bearings in line while you do.
8. **Idle click (before the coupler: once the disc is on there's no room to
   drop the plunger in).** M4 nut in the trap on top of the pillar; M4 × 12 in
   from underneath, a few turns. 623 roller in a click plunger on an M3 × 10
   screwed through both cheeks (no nut, head towards the pot). A seat, the
   click spring, then the plunger, roller up, into the sleeve.
9. **Nyloc and coupler.** M8 washer onto the bolt's end, against the
   bulkhead bearing, then the nyloc. Hold the **arm** still (the drive pins
   stop it turning round) and tighten the nyloc with a 13 mm spanner, from the
   side: the walls are low there until the lid goes on. Tighten it firmly: it
   also clamps the crank plate between the ring and the spacer. Tight = no
   in-and-out play in the arm, the arm still turns freely, and a sheet of
   paper slides between the crank plate and the outer wall, top and bottom.
   Then, lever at idle, press
   the click roller down and slide the coupler onto the bolt, disc first: its
   12-point pocket goes over the nyloc. Try its 12 positions (every 30°) and
   keep the one where the roller drops into the notch at the bottom of the
   disc. If none does, pull it off, tighten the nyloc a little more (never
   loosen it, at most 30°), try again. The coupler tightens nothing; to set it
   again later, take the pot out of its wall first. Then turn the click's M4 × 12 up until the lever clicks crisply.
10. **Sensor.** *Pot:* arm at idle, centre the pot shaft, fit the pot through
    the pot wall with the shaft in the coupler, tighten the grub screw in the
    hub. *AS5600:* the magnet goes into the coupler before step 9.
11. **Magnets for the shell.** Glue two 10 × 3 mm magnets into the two
    pockets on the pod's outer wall, under the arm, on your side (CA glue,
    flush). Mark which face is out with a felt pen; the nacelle magnets must
    attract these.
12. **Check the feel.** Move the lever and let go: back to idle, click. More
    preload on the back screw = stiffer thrust, up to its sleeve (about 2 turns):
    past that the spring goes solid before the front stop and your push lands on
    the crank's roller collar, which snapped on the left side (2026-10-29). On
    the front screw = harder brake. Not settling exactly at idle: back the click screw off a little.
13. **Cap.** Glue the silver cap over the bolt head once everything works.

*Friction mode:* the TPU `friction_ring` replaces the M8 washer in step 6 and
the thrust spring and plunger are left out; set the friction by turning the
arm before the lock screw in step 7.

---

## F. Build the two grips

1. **Dressing (test fit first).** Slide the **red ring** over the grip's
   inner flange (the head end) and the **silver collar** over the outer
   flange; a drop of CA under each. Glue the **silver nozzle** on the grip's
   flat outer end, centred. Let it cure before the grip takes any twist.
2. Thread the harness up through the arm: in at the exit hole on the
   arm's inner face, out at the top of the peg, straight up its centre.
   (The first right arm, plate 1, still has the old groove on the peg's outer
   face; press the wires into it, the head's neck closes it.) *Prototype: 7 wires, no yellow (the lever
   pot joins inside the pod); red and purple insulated for later haptics.*
3. Fit the trigger in the front flat of the head (its nut through the big
   opening on the inboard side) and the thumb button in the **inboard cap**
   (v0.7: there is no top button), and solder them. Black goes to one leg of each button **and on to the twist
   pot**: solder a ~10 cm black jumper from a button's GND leg, long enough to
   run down the axle to the pot's outer leg (step 5).
4. **Haptics.** Coin motor on the red (+) and purple (−) wires, 100 nF across
   them. Glue it into the pocket at the bottom of the motor sleeve, push the
   sleeve down the axle.
5. Twist pot: cut off its pins and solder the leads straight onto the board's
   pads. Push the pot into the axle tip, shaft out, its **board in the slot
   underneath the tip** (the board stops the body turning, so snap off the
   small anti-rotation tab). Leads down the axle, retainer over the bushing,
   pot nut, retainer onto the axle tip (2 × M3).
6. In each end of the arc groove on the head face, a spring shim (`twist_shims`, start with the
   3.5 mm ones), then a **soft** twist spring. Push the PETG pot hub into the hex pocket at the
   grip's closed end, through the bore. Centre the pot shaft and slide the grip on: line a gap
   between its bore ribs up with each of the retainer's 2 screw heads, its tab drops between the
   springs, the shaft goes into the hub. Turn the grip until the hub's hole shows through the side
   hole, and tighten the M3 × 3 grub through it.
7. Slide the head down onto the arm's peg (its neck wraps the top of the
   arm), harness clear, and fit the 2 × M3 × 12 through the neck into the arm's
   back and front edges. *Arm printed before 2026-10-21 (right arm): drill
   each pilot first, 2.5 mm, 10 mm deep, through the head's holes as a guide.* Screw on the inboard cap with its thumb button (4 × M3 × 10).

---

## G. Build the console

1. **Breadboard.** Clip one power rail off a half breadboard (adhesive back) at
   its dovetail tabs; keep the other for 5 V and GND. Put the **Arduino Micro**
   across the centre channel, USB end to the rear, about 9 mm in from the rear
   edge (the plug needs that room to bend down to the clamp). Put the **PCF8574
   module** face down in front of it, its pin row *across* the strips (along a
   strip, VCC, GND, SDA and SCL all short together); straighten right-angle pins
   first.
2. Stick the breadboard to the console floor, centred, its rear edge 2 mm in
   front of the two ribs at the back.
3. **USB strain relief** (`usb_base` + `usb_cap`, 2 × M3 × 10). Push the
   micro-USB plug in from outside through the rear window and into the Arduino.
   Lay the cable in the base's groove, slide the base down over the two ribs
   against the wall, put the cap on and tighten. A tug from outside now lands on
   the wall, not on the Arduino's socket.
4. *Full build:* the cut-down stripboard (5 V / GND bus and the two motor
   drivers) goes in too; see [WIRING.md](WIRING.md).
5. **With the shell:** the console gets the plain `console_lid` in phase H;
   nothing goes on it, the buttons, toggle, LED and OLED are in the shell.
   **Light build (no shell yet):** print the button panel `console_panel`
   instead. Fit the 7 buttons (D-pad, START, VIEW, CIRCLE) and the LED in it,
   and the ARM toggle in its 6.4 mm hole with the red `shell_arm_guard` under
   the toggle's nut, fins either side of the lever (it flips up the panel =
   armed). Swap it for `console_lid` when the shell comes.

---

## H. Join, wire, flash, calibrate

1. **Join.** Feed each pod's harness through the Ø20 hole into the console;
   bolt the pods to the console sides (3 × M4 × 12 + nut each).
2. **Wire** the levers, grips and motors to the board as in
   [WIRING.md](WIRING.md). For the shell controls (they come in phase I),
   bring a harness out through the console lid's three slots now: one bundle
   per cheek (left: 4 D-pad wires + GND; right: CIRCLE, VIEW, START + GND) and
   one to the front (ARM toggle, LED, OLED's 4 wires). End each in a
   **connector** (Dupont or JST) so the shell can come off later.
3. Screw on the console lid or panel (4 × M3 × 10) and the two pod lids (4 × M3 × 12 each). Stick the rubber feet under
   the pods and the console.
4. **Flash XInput.** Select **Arduino Leonardo w/ XInput** and upload; when the
   IDE says *Uploading…*, short **RST to GND twice quickly**. Windows now shows
   an **Xbox 360 Controller**: check it with `joy.cpl` (Win+R).
5. **Calibrate** (the shell's buttons aren't connected yet, so plug a spare
   button into the VIEW and START inputs for a moment, or calibrate after
   phase I): hold **VIEW**, then hold **START** too for 3 s (LED blinks fast,
   grips buzz). Push both levers fully forward and back, twist both grips
   both ways, let go, press **START**: one buzz = saved. Three buzzes = an axis
   didn't move far enough; move it and press START again.

---

## I. Build and fit the shell

1. **Paint** (optional, do it now, the parts are easier to handle loose):
   mask between the engraved grooves on the cheek tops and roof plate with
   1 mm tape and paint the yellow stripes; paint the two recesses on the
   control strip light blue; then camo and a dark wash in the panel lines,
   dry-brush silver on the edges. Let it cure.
2. **Knobs.** Glue the 2 knobs on the control strip (left and right of the
   blue lights).
3. **Nacelle magnets.** Glue 2 magnets into the rail of each nacelle. Before
   the glue sets, hold the nacelle against its pod: it must **attract**. If it
   repels, flip that magnet.
4. **Join the shell.** Lay the bridge and both cheeks upside down on a soft
   cloth, seams together. Screw the 4 link plates across the seams onto the
   posts inside: 2 per seam, 2 × M3 × 8 each **(test fit)**.
5. **Screen.** OLED onto the back of the screen insert (4 × M2 × 6). Insert,
   then bezel, onto the screen face: 4 × M3 × 12, nuts inside. Roof plate:
   4 × M3 × 10.
6. **Controls.**
   - Left cheek: the 4 D-pad buttons, each with an **orange** square surround
     under its flange.
   - Right cheek: CIRCLE at the top with the **red** square surround; VIEW and
     START below with the **blue** round surrounds.
   - Control strip: the ARM toggle from inside through the strip, the **red
     guard** on the outside (fins either side of the lever), its panel nut on
     top. Wire the contact that **closes when the lever is UP** as ARM. The LED
     goes in the hole on the chamfer above it.
   - Check the buttons' depth: about 26 mm of room behind the cheek faces
     **(test fit)**: use short 16 mm buttons.
7. **Wire** the shell's controls to the three harness connectors from H2.
8. **Fit it.** Pod lids on. Lower the shell over the controller (the arms go
   through the gaps between the cheeks and where the nacelles will sit). Bolt
   each cheek down through its two holes: **M3 × 30**, through the lid into the
   pod's lid boss (they replace those 4 lid screws). The USB cable leaves
   through the opening at the bottom of the bridge's rear wall.
9. **Nacelles.** Push each onto its pod under the arm until the magnets snap
   the rail on. Its rubber feet should touch the desk with the pods' feet.

If you calibrated without the shell's buttons, calibrate now (H5).

---

## J. Mount it and race

1. **Fix it down. Not optional.** At full brake each hand pushes ~9 N about
   25 cm above the desk. Each pod has an ear under the arm (beside the nacelle
   rail) for an **M6 bolt** into a rig or desk insert, a **wood screw**, or a
   **C-clamp** over the desk edge. Two ears are enough.
2. **Height.** Your hands sit about 25 cm above the surface it stands on: on a
   keyboard tray or rig plate at about elbow height minus 25 cm, your forearms
   stay level.
3. **Game.** In Galactic Racer it is an Xbox 360 controller: the default
   controls work ([CONTROL_MAPPING.md](CONTROL_MAPPING.md)). Set the game's
   deadzones to minimum.
4. **Ramjet.** Flip the ARM toggle **up**: one R3 press, the game arms the
   ramjet, the ARMED LED lights. Shove a lever through the gate to fire it.
   Flip **down** to disarm. **First race check:** if the game ever disarms by
   itself while the switch is still up, hold **VIEW** and flip the switch: that
   re-aligns it without sending a press.

---

## K. Troubleshooting and maintenance

| Symptom | Likely cause | Fix |
|---|---|---|
| LED double-blinks, console buttons dead | PCF8574 not found on I2C | check SDA/SCL (pins 2/3) and `PCF_ADDR` (0x38 / 0x20) |
| LED blinks slowly | never calibrated | phase H5 |
| Three buzzes at calibration | an axis didn't move far enough, or a lever wasn't at idle on START | move it, press START again |
| Lever doesn't come back to idle exactly | click preload too high | back the click screw off |
| Released lever swings into brake | no / too little damping grease | regrease the pistons (E2) |
| No wall at the gate | gate preload too low | M5 screw in 1–2 turns more |
| Pitch drifts when you twist and push | twist springs too stiff | use the soft 0.4 mm-wire springs |
| ARM state and the game disagree | the game disarmed by itself | hold VIEW and flip the toggle |
| Windows doesn't see an Xbox controller | not flashed as XInput, or a charge-only USB cable | H4, and a data cable |
| Nacelle falls off | a magnet glued the wrong way round | flip it (I3) |

**Getting inside.** Pull the two nacelles off; undo the 4 cheek bolts; unplug
the shell harness; lift the shell. Put 4 short M3 screws back into the pod
lids if you run it without the shell. Everything else is as in phases E–H.
