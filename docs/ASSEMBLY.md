# Build guide

Plan on about one weekend once the parts have arrived. You'll need a
soldering iron, a 4 mm drill, screwdrivers and
hex keys.

## 1. Side pods and pivots (×2, mirrored)

![inside a pod](img/internals.jpg)

Each pod holds the lever pivot: an M8 bolt that turns on two skateboard
bearings, with the arm locked on the outside and a printed coupler on the
inside. The coupler drives the sensor (pot or AS5600 magnet) and has the notch
for the idle click.

The return springs work on a separate **crank plate** in the bay between the
bulkhead and the outer wall. The arm drives it through two M4 drive pins, so
the spring force never goes through the bolt's thread, which would slowly
loosen the pivot. The same two pins are the **hard stops**: at −15° and +50°
they reach the ends of their slots in the 10 mm outer wall. A yank on the
lever goes from the arm, through the pins, into the wall. It never reaches the
coupler, so idle can't drift.

```
 outside                                                                      inside
 [cap][arm|bolt head] washer [608|outer wall] ring [crank plate] spacer [608|bulkhead] washer nyloc [coupler+2 grubs] … [pot / AS5600]
                    └── 2 × M4 drive pins ──┘
```

1. **Bearings.** Press one 608 into the outer wall from outside. The
   bulkhead (the inner wall with the second bearing) is its own part since
   v0.7: press the other 608 into it on the bench, flush with its inboard
   face, and keep it out of the pod until the crank plate is in.
2. **Return springs.** Each tube takes, from the middle outwards: plunger,
   spring, seat. Thrust tube (pilot side): the long-neck plunger (T) and the
   soft 36 mm spring (Tevema D11975). Brake tube (front): the short-neck
   plunger (B) and the stiff 34.4 mm spring (D12347Q). Push each plunger in
   until its peg hole shows in the slot, turn the M3 × 10 peg in until its
   head just touches the tube, then one turn back. Never force it (plungers
   without a letter have a half-depth hole: stop when it gets tight).
   Then drop an M5 nut into the slot on top of the end of each tube (a corner
   down, it drops into its hex) and screw the preload screw in from outside
   the pod, through the nut, until it touches the seat (M5 × 25 at the back,
   M5 × 35 at the front; the heads stand about 12 mm proud there).
   *Other springs?* At full brake the spring is squeezed about 11 mm, so its
   free length minus 11 mm must be at least 2 mm more than its fully-closed
   (solid) length, and the tubes must be resized (`brake_spring` /
   `thrust_spring` in `cad/params.scad`).
3. **AS5600 plate (AS5600 build only).** Screw the plate to the pot wall
   (2 × M3 × 10, heads towards the coupler) and drop the AS5600 board into the
   pocket, chip towards the coupler, wires out through the pot hole. A dot of
   hot glue on two corners holds it. Do this now: the coupler covers the
   screws later.
4. **Crank plate.** Put the 623 roller on an M3 × 16 and screw it into the
   crank plate from the roller side (no nut) until the roller sits on the
   small boss and still spins freely. Nothing else may stick out of the
   plate's outer face:
   it runs 0.5 mm from the outer wall. Before the plate, grease the printed
   ring onto the outer bearing's inner ring, inside the wall's round hole,
   centred. Then drop the plate into the bay a millimetre off the wall,
   roller down between the two plunger heads, and push it out onto the ring.
   Then slide the bulkhead down between its two rails (bearing towards the
   pot), with two M3 nuts in the slots in its foot, and start 2 × M3 × 10 up
   through the floor into them. Leave them loose.
5. **Pivot.** Drop the M8 × 80 bolt head into the hex pocket on the arm's
   outer face. From outside, slide the arm with its bolt through a washer
   (or the TPU friction ring, see step 11), the outer bearing, the ring, the
   crank plate's centre hole, the spacer and the inner bearing. Fit the two
   M4 × 35 drive pins (8.8 steel) through the arm, the arc slots and the
   snug plain holes in the crank plate: nothing to screw, they only turn it.
   Then tighten the two bulkhead screws: the bolt has lined up the bearings.
6. **Nyloc and coupler.** An M8 washer onto the bolt's end, against the
   inner bearing, then the nyloc: hold the **arm** and tighten it firmly with
   a 13 mm spanner (it also clamps the crank plate between the ring and the
   spacer; paper must still slide between the plate and the wall, top and
   bottom) while the arm still turns freely (the pod's
   side walls are low until the lid goes on, so the spanner gets in from the
   side). Then slide the coupler onto the bolt up to the nyloc, lever at idle,
   turn it until the idle-click roller drops into the notch under its disc,
   and lock it with **two M3 × 3 grub screws** (a drop of Loctite 243) down
   the small holes in the front and back of the rim, 1.5 mm hex key, until
   they bite the bolt thread. The sensor can never slip, and the click always
   sits at idle, because the coupler no longer tightens the nut.
7. **Sensor.**
   - *Pot:* with the arm at idle, centre the pot shaft, fit the pot through
     the thin pot wall with the shaft in the coupler, and tighten the M3 × 3
     grub screw at the bottom of the hole in the coupler's hub.
   - *AS5600:* press the 6 × 2.5 mm magnet into the pocket in the end of
     `coupler_as5600` (a drop of CA glue) before step 6. There's nothing to
     align: calibration finds idle.
8. **Idle click.** Put an M4 nut in the trap on the pillar under the coupler.
   Fit the 623 roller in the click plunger: an M3 × 10 screwed through both
   cheeks (no nut), head on the side towards the pot. Put the click spring
   (D11742) on a seat, drop it all into the sleeve, and turn the M4 × 12 in
   from underneath until you feel a crisp click at idle (fully in = about
   13 N, head flush with the floor = about 9 N).
9. **Tune the feel.** Move the lever and let go: it should return to idle and
   click. More preload on the back screw = stiffer thrust. More preload on the
   front screw = harder brake. If the lever doesn't settle exactly at idle,
   back off the click screw a little.
10. **Afterburner gate.** The gate is a separate insert that screws to the
    outer wall under the arm (do it before the arm goes on). On the bench:
    fit a 623 roller with an M3 × 10 through both cheeks of a click plunger
    (no nut); from the insert's open end, a seat, the D12098E spring, then the
    plunger, base first, the screw head in the slot along the outer side. Push
    it past the two small holes and screw in the two M3 × 16 stop pins. Slide
    an M4 nut into the slot at the outer end and turn the M4 × 12 in all the
    way: that is the designed 3 mm of preload (more would close the spring up
    at the front stop). Then the insert onto the wall: two pegs into their
    holes, 2 × M3 × 16 through the ears. Push the lever forward: at 40° you
    should hit a clear wall, and past it the lever should spring back to the
    gate. More screw = harder wall.
11. **Damping grease.** Coat the thrust and brake pistons with heavy damping
    grease (~350 Pa·s, e.g. Nyogel 767A or a "very heavy" RC damping grease)
    before they go in. Without it, a lever you let go of at full thrust
    swings through idle into the brake stop, and the game sees a brake spike.
    The Unreal twin (`sim/`) measured this: dry, it bangs into the far stop;
    with ~350 Pa·s it settles within 0.5° of idle. The price is about 3 N of
    extra drag on fast moves; a lighter grease (~130 Pa·s) halves that and
    still stops a full-thrust release inside the 1.5° dead band.
12. **Cap.** Glue the silver cap over the bolt head and drive pins once
    everything works.
13. **Friction mode (optional).** For a thrust that stays where you leave it,
    use the printed TPU `friction_ring` instead of the M8 washer in step 5,
    and leave out the thrust spring and its plunger. Set the friction by
    turning the arm to tighten the coupler (before the lock screw in step 6).
    The brake spring still returns the lever to idle.

## 2. Grips (×2, mirrored)

![grip](img/grip.jpg)

1. Thread the 8-wire harness ([WIRING.md](WIRING.md)) up through the arm:
   in at the exit hole on the arm's inner face, out at the top of the peg.
2. Fit the thumb button (top flat) and the trigger (front flat) into the head
   and solder them.
3. **Haptics.** Solder the coin vibration motor to the red (+) and purple
   (−) wires, with the 100 nF capacitor across them. Glue the motor flat into
   the pocket at the bottom of the motor sleeve, wires along the channel, and
   push the sleeve all the way down the axle. A drop of glue stops it
   rattling.
4. Solder the twist pot. Fix it to the **retainer** with the shaft on the
   outside, feed its leads down the axle, and screw the retainer to the axle
   tip (2 × M3).
5. Put one spring in each end of the arc groove on the head face. Use the
   **soft** 0.4 mm-wire springs from the BOM: the stiffer the centring, the
   more a wrist twist pushes the lever and steers (see
   [CONTROL_MAPPING.md](CONTROL_MAPPING.md#twist-cross-talk)). Centre the
   pot shaft and slide the grip on so its tab drops between the springs.
   Tighten the M3 × 3 grub screw at the bottom of the hole in the grip.
6. Push the head onto the arm's peg, keeping the harness clear; the neck runs
   down over the arm. Fit the 2 × M3 × 12 through the neck into the arm's front
   and back edges (v0.7; no cross bolt). Close the inboard cap (4 × M3 × 10).

## 3. Console

![console](img/bluejet.jpg)

1. *With the v0.6 shell* the buttons, ARM toggle, LED and OLED go in the
   shell instead (step 7): the console gets the plain `console_lid`, with its
   three slots for the wiring, and no Bluejet cover.
   Fit the 16 mm buttons and the LED into the panel, and the optional OLED
   behind the display window. Wire the 8 console buttons to the PCF8574
   module ([WIRING.md](WIRING.md#console-pcf8574-module)).
2. Bolt the Bluejet cover base over the ARM button (2 × M3 + nuts). Push the
   1.75 mm filament pin through the knuckles and melt or bend the ends.
3. Fix the Pro Micro between its stops with the USB port at the rear window.

## 4. Join it up

1. Feed each pod's harness through the Ø20 hole into the console and bolt
   the pods to the console sides (3 × M4 × 12 each, heads inside the pod and
   nuts inside the console: a panel boss is in the way of the key from the
   console side at the low front hole).
2. Wire everything to the Pro Micro ([WIRING.md](WIRING.md)), then screw on
   the panel and the two pod lids (or, with the skin, leave the pods open and
   go on to step 7 after calibrating).
3. Stick the rubber feet underneath.
4. **Fix it down.** This is not optional. At full brake, each hand pushes
   about 9 N about 25 cm above the desk, enough to slide or tip a 1.2 kg
   printed body. Each pod has an ear at the foot of its outer wall, under the
   arm, with a slot for:
   - an **M6 bolt** into a sim rig, keyboard tray or desk insert, or
   - a **wood screw** into a desk, or
   - a small **C-clamp** on the flat of the ear, over the desk edge.

   Two fixed ears are enough; the console is held between the pods.

**Height.** Your hands sit about 25 cm above the surface the controller
stands on. To keep your forearms level and your elbows supported during a
long race, mount it lower than your desk: on a keyboard tray or a rig plate
at about elbow height minus 25 cm.

## 5. Flash the firmware

1. Install the [Arduino IDE](https://www.arduino.cc/en/software).
2. **File → Preferences → Additional boards manager URLs**, add
   `https://raw.githubusercontent.com/dmadison/ArduinoXInput_Boards/master/package_dmadison_xinput_index.json`
3. **Boards Manager** → install **XInput AVR Boards**.
   **Library Manager** → install **XInput** by David Madison.
4. **Test first (debug mode).** Select the ordinary **Arduino Leonardo**
   board and upload `firmware/PodWheel/PodWheel.ino`. Open the Serial Monitor
   at 115200. You will see the raw values, the lever angles, the mixed
   outputs and every button. Check that each control does what you expect.
   This build is also a DirectInput gamepad with separate axes, for games
   that need it ([CONTROL_MAPPING.md](CONTROL_MAPPING.md#directinput-games-and-sims)).
5. **Go XInput.** Select **Arduino Leonardo w/ XInput** and upload. XInput
   boards have no serial port for the IDE to reset them, so when the IDE says
   *"Uploading…"*, short the Pro Micro's **RST pin to GND twice quickly**.
   That starts the bootloader for 8 seconds.
6. Windows now shows an **Xbox 360 Controller**. Press Win+R, run `joy.cpl`,
   and check the inputs, or use any online gamepad tester.

> To go back to debug mode later, select the normal Leonardo board and use the
> same double-reset trick.

## 6. Calibrate (do it once)

1. Hold **VIEW**, then press and hold **START** too, for 3 seconds. The LED
   blinks fast and the grips buzz once.
2. Push **both levers** all the way forward and all the way back.
   **Twist both grips** fully in both directions (and press the pedal, if
   fitted).
3. Let go of the levers (they spring back to idle) and the grips, and press
   **START**. One buzz: saved in EEPROM.

Three buzzes means it wasn't saved: an axis didn't move far enough, or a lever
wasn't on idle when you pressed START. Move it and press START again.
CIRCLE cancels. Details are in
[CONTROL_MAPPING.md](CONTROL_MAPPING.md#calibration).

A slow-blinking LED means the controller has never been calibrated. It still
works with rough default values.

## 7. Shell: the podracer look (v0.6, optional)

![v0.6 shell](img/v06/exploded.png)

The shell is cosmetic: it touches no moving part and carries no load, so the
controller works the same without it. Build, test and calibrate the
controller first (steps 1–6). With the shell, the console buttons, the ARM
toggle, the LED and the OLED live in the shell, not on the console panel.

1. **Paint first** (optional): the yellow stripes in the grooves on the cheek
   tops and roof plate, the blue light recesses on the control strip, camo
   and a weathering wash. Glue the 2 knobs on the strip.
2. **Magnets.** Glue a 10 × 3 mm magnet into each of the two pockets on each
   pod's outer wall (under the arm, on your side) and the two in each nacelle
   rail. Check the polarity
   before the glue sets: each rail must *attract* its pod.
3. **Join the shell.** Lay the bridge and the two cheeks upside down on the
   bench, seams together. Screw the 4 link plates across the seams onto the
   posts inside (2 per seam, 2 × M3 × 8 each).
4. **Screen.** Screw the OLED onto the back of the screen insert (4 × M2 × 6).
   Insert, then bezel, onto the screen face: 4 × M3 × 12, nuts inside.
   Roof plate: 4 × M3 × 10.
5. **Controls.**
   - Left cheek: the D-pad, with an orange square surround under each
     button's flange.
   - Right cheek: CIRCLE (red square surround) at the top, VIEW and START
     (blue round surrounds) below.
   - Control strip: the ARM toggle through the red guard (the guard's fins
     either side of the lever), with the contact that closes when the lever
     is UP wired as ARM; the LED in the hole on the chamfer above it.
6. **Wire** them to the PCF8574 and the Pro Micro as in
   [WIRING.md](WIRING.md), through the three slots of the console lid. Put a connector in the harness (Dupont or JST), so the shell can
   be lifted away without unsoldering. The USB cable leaves through the
   opening at the bottom of the bridge's rear wall.
7. **Fit it.** With the pod lids on, lower the shell over the controller and
   bolt each cheek down through its two holes: 2 × M3 × 30, through the lid
   into the pod's lid bosses (in place of those lid screws).
8. **Outer nacelles.** Push each onto its pod under the arm: the magnets pull
   its rail onto the pod (one rail, on your side: the afterburner gate housing
   fills the other side under the arm). The desk ear stays reachable beside it.

**Maintenance.** Pull the nacelles off; undo the 4 cheek bolts; unplug the
harness and lift the shell off. Everything is then as without the shell (put
4 short screws back in the lids).

### v0.5 skin (superseded)

The bolt-on v0.5 skin (pod skirts, armour plates, console hood) is still in
`cad/skin.scad` and exports with `SKIN_V05=1 tools/export_stl.sh`; its
instructions are in this file's git history.
