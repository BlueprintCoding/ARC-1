# Bill of materials

Every part below is a real product from one of four shops, chosen so a Swiss
build arrives within about a week. Prices are what the carts showed in
October 2026, VAT included. **Total: about 410 CHF**. That includes 3 kg of
filament (~95 CHF) and generous packs (100 screws where you need 4), so the
parts that end up in one ARC-1 cost much less. Anywhere else, the generic
descriptions in each row are enough to find the same parts.

| Shop | What | Total |
|---|---|---|
| [Bastelgarage.ch](https://www.bastelgarage.ch) | Electronics, M3 screws, grub screws, filament | 218.60 CHF |
| [Galaxus.ch](https://www.galaxus.ch) | Board, USB cable, bearings, stripboard, clamps | 98.07 CHF |
| [Hornbach.ch](https://www.hornbach.ch) | M4 / M5 / M8 screws, nuts, washers, rubber feet | 69.70 CHF |
| [Tevema webshop](https://webshop.tevema.com) | The five springs | about €64 + shipping |

## Electronics

| Qty | Part | Shop | Notes |
|---|---|---|---|
| 1 | Arduino Micro (ATmega32U4, 5 V) | Galaxus | Same chip and pin numbers as the Pro Micro; either works. Pins 14/15/16 are labelled MISO/SCK/MOSI. |
| 1 | USB-A → micro-USB cable, 1 m | Galaxus | Must carry data |
| 4 | 10 kΩ linear pot WH148, 16 mm, 6 mm shaft, **15 mm shaft**, 270° | Bastelgarage | Two levers, two grips. The couplers and grips are sized for a 15 mm shaft with a 7 mm bushing (`pot_shaft_len`, `pot_bushing_len` in `cad/params.scad`). |
| 13 | 16 mm momentary push button, IP67 stainless | Bastelgarage | 4 on the grips, 4 D-pad, Start, View, Circle, Bluejet + 1 spare (AUX). With the v0.6 ARM switch below, 12 are enough. |
| 1 | Mini toggle switch, SPDT ON-ON, **M6** threaded bushing (MTS-102 type) | Bastelgarage, "Toggle Switch ON-ON MTS-102", CHF 1.90 | **v0.6** ARM switch: flip up = armed, down = disarmed. Wired like the ARM button (common to GND, one throw to PCF P4). |
| 1 | PCF8574 I2C port expander module (PCF8574AT, 0x38) | Bastelgarage | Reads the 8 console buttons over I2C; built-in pull-ups |
| 2 | Coin vibration motor, 10 × 2.7 mm, 3 V | Bastelgarage | One in each grip, in the printed `motor_sleeve` |
| 1 | Resistor set, 600 pcs, 1/4 W | Bastelgarage | Uses 2 × 1 kΩ (motor drivers) and 1 × 330 Ω (LED) |
| 1 | Ceramic capacitor set, 300 pcs | Bastelgarage | Uses 6 × 100 nF: one per pot wiper, one across each motor |
| 1 | Transistor set, 170 pcs | Bastelgarage | Uses 2 × S8050 (or 2N2222 / BC337) |
| 1 | Diode set, 100 pcs | Bastelgarage | Uses 2 × 1N4148 (motor flyback) |
| 2 | 5 mm red LED | Bastelgarage | ARMED / status (one spare) |
| 1 m | Rainbow ribbon cable, 40 wires, 28 AWG | Bastelgarage | Peel 10-wire strips for the two 8-wire lever harnesses |
| 1 | Heat-shrink set, 140 pcs | Bastelgarage | |
| 1 | Stripboard, 145 × 65 mm | Galaxus | 5 V / GND bus and the two motor drivers; cut to fit the console |

**Optional: AS5600 magnetic encoders for the levers** (no wear at idle, ~3× the resolution)

| Qty | Part | Notes |
|---|---|---|
| 2 | AS5600 encoder board **with its 6 × 2.5 mm diametric magnet** | Bastelgarage stocks them. Measure the board and set `as5600_pcb` in `cad/params.scad` before printing the plate. Replaces the two lever pots. |
| 1 | TCA9548A I2C multiplexer board | Both AS5600 have the same address. |

**Optional: brake pedal**: any pedal with a 5–10 kΩ pot, e.g. from an old racing wheel. Wiper to pin 4.

**Optional: 1.3" OLED (SH1106 / SSD1306, I2C)**: fits the console bezel, on the I2C bus. Firmware support is planned.

## Springs (Tevema)

The spring tubes in `cad/spring.scad` are sized for these exact springs. If
you buy others, set their free length in `thrust_spring` / `brake_spring` in
`cad/params.scad` and check the compressed length at full travel stays above
the spring's solid length.

| Qty | Tevema # | Size | Rate | Used for |
|---|---|---|---|---|
| 3 | D11975 | 1.0 wire, 9 OD × 36 | 2.09 N/mm | **Thrust** return (1 spare) |
| 3 | D12347Q | 1.4 wire, 10 OD × 34.4 | 6.48 N/mm | **Brake** return (1 spare). 23.7 mm long at full brake vs 18.4 mm minimum. |
| 3 | D11742 | 0.8 wire, 8.3 OD × 13 | 2.83 N/mm | Idle click (1 spare) |
| 5 | D21050 | 0.4 wire, 5.4 OD × 10.9, stainless | 0.51 N/mm | Twist-grip centring (1 spare). Soft on purpose: stiffer springs push the lever when you twist, and the pod steers. |
| 3 | D12098E | 1.1 wire, 7.5 OD × 16 | 10.35 N/mm | **Afterburner gate** (1 spare). ~3 mm preload, up to ~5.5 mm at the stop (10.5 mm long, 9.3 mm minimum). |

## Hardware

| Qty used | Part | Shop | Used for |
|---|---|---|---|
| 4 | 608ZZ bearing (8 × 22 × 7) | Galaxus | Two per lever pivot |
| 6 | 623ZZ bearing (3 × 10 × 4) | Galaxus | Rollers: crank plate, idle click and afterburner gate, on each side |
| 2 | M8 × 80 hex bolt, DIN 931, zinc-plated | Hornbach (50) | Pivot axles. The coupler bore is sized for 80 mm (`bolt_len`). |
| 2 | M8 nyloc nut, DIN 985 | Hornbach (100) | On a washer against the bulkhead bearing (v0.7; was in the coupler slot) |
| 4 | M8 washer, DIN 125, 1.6 mm (polyamide) | Hornbach (100) | Between arm and outer bearing, and under the nyloc (v0.7) |
| 4 | M4 × 35 socket head, DIN 912, **zinc-plated 8.8 steel** | Hornbach (100) | Drive pins, arm → crank plate (v0.7: they slide through plain holes, the nyloc clamps the plate). They are also the hard stops, so no stainless A2 screws. |
| 4 | M3 × 12 socket head | Bastelgarage (from the M3 assortment) | Grip head onto the arm, 2 per side through the neck (v0.7; replaces the M4 × 35 cross bolt through the peg) |
| 10 | M4 × 12 socket head + M4 nut | Hornbach (100) | Join the pods to the console (3 per side); idle-click preload (in from under the pod) and afterburner gate preload (fully in = the designed preload), 1 each per side |
| 2 | M5 × 25 socket head + M5 nut | Hornbach (100) | Thrust preload |
| 2 | M5 × 35 socket head + M5 nut | Hornbach (100) | Brake preload |
| 2 | M3 × 16 socket head | Bastelgarage | Crank roller axles: in from the roller side, threaded into the crank plate (no nut: the plate runs 0.5 mm from the wall) |
| 4 | M3 × 16 socket head | Bastelgarage | Gate stop pins, 2 per pod: across the gate insert, the plunger rests on them |
| 4 | M3 × 16 socket head | Bastelgarage | Gate insert onto the outer wall, 2 per pod (v0.7) |
| 4 | M3 × 10 socket head | Bastelgarage | Idle-click and gate roller axles, threaded through both cheeks (no nut) |
| 4 | M3 × 10 | Bastelgarage | Plunger pegs (they hold the springs' preload) |
| 4 | M3 × 10 socket head + M3 nut | Bastelgarage | Bulkhead into the pod, 2 per pod, up through the floor into nuts in its foot (v0.7) |
| ~24 | M3 × 10 / M3 × 12 | Bastelgarage | Lids, panel, head covers, retainers (straight into printed pilot holes; the 4 panel screws into captive M3 nuts in the console since 2026-10-24) |
| 4 | M3 nut | Bastelgarage | Panel screws: one in each of the console's 4 wall blocks (v0.8, plate 24) |
| 4 | M3 × 30 button head | Bastelgarage | **v0.6 shell**: the cheeks down through the pod lids into the lid bosses (instead of 4 of the lid screws) |
| 8 | M3 × 8 button head | Bastelgarage | **v0.6 shell**: 4 link plates joining the bridge to the cheeks (inside) |
| 4 | M3 × 10 button head | Bastelgarage | **v0.6 shell**: roof plate |
| 4 | M3 × 12 button head + M3 nut | Bastelgarage | **v0.6 shell**: screen bezel and insert, nuts inside |
| 4 | M2 × 6 | Bastelgarage | **v0.6 shell**: the 1.3" OLED onto the screen insert |
| 8 | Neodymium disc magnet 10 × 3 mm (N42 or stronger) | Bastelgarage | **v0.6 shell**: 2 in each outer nacelle's rail, 2 in each pod's outer wall, glued (mind the polarity: they must attract) |
| 4 | Rubber foot, as under the pods | Hornbach | **v0.6 shell**: under the outer nacelles |
| 8 | M3 × 8 button head | Bastelgarage | *v0.5 skin only*: pod skirts into the lid bosses |
| 8 | M3 × 10 button head | Bastelgarage | *v0.5 skin only*: pod top plates into the skirt columns |
| 20 | M3 × 12 button head + M3 nut | Bastelgarage | *v0.5 skin only*: 16 for the pod armour plates (nut inside the pod), 2 for the console front plate, 2 for the display hood (nuts under the panel) |
| 1 | Cyanoacrylate or 2-part epoxy | Bastelgarage | Grip collars, rings and nozzles onto the grips; knobs onto the shell; magnets |
| — | 1 mm masking tape + yellow, blue and grey acrylic paint, or vinyl stripes | any hobby shop | **Optional**: racing stripes in the engraved grooves, the blue lights, camo and a weathering wash |
| 4 | M3 × 3 grub screw | Bastelgarage (10) | Pot shafts: in each coupler (it rides on the nyloc's hex since 2026-10-24, no grubs on the bolt) and in each grip's PETG pot hub (reached through a hole in the TPU grip). Each sits at the bottom of a 5 mm hole, so a 1.5 mm hex key reaches it. |
| 1 | Loctite 243 | Bastelgarage | On the grub screws and the M3 axles |
| 1 | Heavy damping grease, ~350 Pa·s (e.g. Nyogel 767A, or RC "very heavy" damping grease) | Galaxus: Tamiya 300 000 cSt silicone diff oil (~300 Pa·s), bought | On the thrust and brake pistons: stops a released lever slamming through idle (see ASSEMBLY step 11) |
| 12 | Self-adhesive rubber bumper, 20 mm | Hornbach (30) | Under the pods and console |
| 2 | Screw clamp, 150 mm | Galaxus | **Desk mount**: one on each pod's ear. Without it the controller slides at full brake. |
| 1 | 30 mm of 1.75 mm filament | — | Bluejet cover hinge pin |

## Filament (Bastelgarage)

| Qty | Filament | For |
|---|---|---|
| 2 kg | PETG grey, 1.75 mm (eSun) | Everything except the grips |
| 1 kg | TPU-95A black, 1.75 mm (eSun) | Grips and the optional friction rings |

For the look in the renders, print the Bluejet cover in red and the caps in
silver; the grey PETG works for every part if you don't have those colours.

The **v0.6 shell** (the "arch bridge" podracer look) adds:

| Qty | Filament | For |
|---|---|---|
| ~1.0 kg (buy 2 spools) | Blue PLA or PETG (a dull "steel blue") | Bridge (~265 g), cheeks (~200 g each), outer nacelles (~150 g each at 8 % infill) |
| ~60 g | Grey PLA | Roof plate |
| ~45 g | Silk silver PLA | Screen bezel, grip collars and nozzles (and the arm caps, head covers) |
| ~25 g | Black PLA | Screen insert, 2 knobs |
| ~15 g | Red PLA | ARM toggle guard, grip rings, the CIRCLE surround |
| ~5 g | Orange PLA, blue PLA | D-pad surrounds (4), VIEW / START surrounds (2) |
| ~200 g | Bone / sand PETG | The arms (same part, a different colour; still PETG) |

The v0.5 skin (superseded by the v0.6 shell) used, instead:

| Qty | Filament | For |
|---|---|---|
| ~450 g | Blue PLA or PETG (a dull "steel blue") | Pod skirts, pod armour plates |
| ~150 g | Grey PLA / PETG (the grey above works) | Pod top plates, console front, display hood, 2 escutcheons |
| ~60 g | Silk silver PLA | Arm caps, grip-head flanges, grip collars and rings |
| ~40 g | Red PLA | Grip end caps, the CIRCLE escutcheon |
| ~10 g | Amber / orange PLA | The D-pad surround |
| ~200 g | Bone / sand PETG | The arms (same part, a different colour; still PETG) |

## Printed parts

Export them with `tools/export_stl.sh` (see the README). All parts fit a
220 × 220 mm bed. The suggested colours match the renders: gunmetal body,
slate lids, bone arms, black TPU grips, red Bluejet cover.

| File | Qty | Material | Supports | Notes |
|---|---|---|---|---|
| `pod_right` / `pod_left` | 1 + 1 | PETG | no | Prints upright, open top. Holds both bearings, the afterburner gate housing and takes the hard stops, so 4 walls, 30 % infill, 100 % around the drive-pin slots (a modifier). |
| `pod_lid_right` / `_left` | 1 + 1 | PLA / PETG | no | Prints upside down |
| `arm_right` / `arm_left` | 1 + 1 | **PETG** | no | Prints flat. 5 walls, 40 % infill: it takes the lever load. |
| `arm_cap_x2` | 2 | silk silver PLA | no | Glued over the bolt head |
| `coupler_right` / `_left` | 1 + 1 | PETG | no | Disc down. Pot version. |
| `coupler_as5600_right` / `_left` | 1 + 1 | PETG | no | *Instead of the above for AS5600 levers*: magnet pocket in the end. |
| `as5600_plate_x2` | 2 | PETG | no | *AS5600 only*: holds the board on the pot wall |
| `friction_ring_x2` | 2 | **TPU** | no | *Optional friction mode*: replaces the M8 washer |
| `spacer_x2` | 2 | any | no | 21.5 mm with a 22 mm flange since v0.7, flange down |
| `crank_ring_x2` | 2 | any | no | v0.7: crank plate → outer bearing |
| `crank_right` / `crank_left` | 1 + 1 | **PETG** | no | Return-spring crank plate. 100 % infill around the pin holes. |
| `plunger_thrust_x2`, `plunger_brake_x2` | 2 each | PETG | no | Print lying down |
| `spring_seat_x8`, `click_legs_x4` | 8, 4 | PETG | no | Two plungers for the idle click, two for the afterburner gate (v0.7: two guide legs, 2026-10-23) |
| `motor_sleeve_x2` | 2 | any | no | Holds the coin motor at the bottom of the grip axle |
| `grip_head_right` / `_left` | 1 + 1 | PETG | touching the bed only | Inboard face down, axle up |
| `grip_head_cover_right` / `_left` | 1 + 1 | silk silver PLA | no | |
| `grip_right` / `grip_left` | 1 + 1 | **TPU 95A** (or PETG) | no | Closed end on the bed |
| `grip_retainer_x2` | 2 | PETG | no | |
| `console` | 1 | PLA / PETG | no | |
| `console_lid` | 1 | PLA / PETG | no | **v0.6**: plain lid for the console; the controls are in the shell. Three slots pass the wiring. |
| `console_panel` | 1 | PLA / PETG | no | **Light build (no shell)**: the button panel, with the D-pad, Start, View, Circle, the LED and a 6.4 mm hole for the ARM toggle. Print the red `shell_arm_guard` with it. With the shell, print `console_lid` instead. Labels are engraved on top; a colour change for the last 0.6 mm makes them pop. |
| `bluejet_cover_base`, `bluejet_cover_hood` | 1 each | red PLA | no | |

### Shell (v0.6, cosmetic): the arch bridge

`cad/shell.scad`. One outer skin around the unchanged mechanism, in three
big pieces plus two outer nacelles; nothing carries a load or touches a
moving part. Keep the `pod_lid_*` (the cheeks bolt down through them) and
leave out the `bluejet_cover_*` (the ARM toggle replaces it). Walls 2.4 mm.
None needs supports: `tools/check_stl.py` reports what's left facing down at
more than 45°, all small (hole roofs, the 38 mm OLED opening, ≤ 63 mm² patches).

| File | Qty | Material | Orientation (as exported) | Notes |
|---|---|---|---|---|
| `shell_bridge` | 1 | blue | roof down | 208 × 218 × 140: needs the whole 220 bed. 3 walls, 10 % infill. |
| `shell_cheek_right` / `_left` | 1 + 1 | blue | standing on the seam face | 136 × 218 × 90. The seam face is a thin ring of wall: use a brim. Right = Circle / View / Start, left = the D-pad. |
| `shell_nacelle_right` / `_left` | 1 + 1 | blue | on its base | Solid part: 3 walls, **8 % infill**. Glue 2 magnets in its rail. |
| `shell_roof_plate` | 1 | grey | flat | |
| `shell_bezel` | 1 | silver | flat | |
| `shell_screen_insert` | 1 | black | face down | The HUD engraving is on the bed face; standoffs for the OLED on top |
| `shell_arm_guard` | 1 | red | on its back | Clamped by the toggle's panel nut |
| `shell_surround_sq_x5` | 4 + 1 | orange, red | flat | Under the D-pad buttons and CIRCLE |
| `shell_surround_rd_x2` | 2 | blue | flat | Under VIEW and START |
| `shell_knob_x2` | 2 | black | flat | Glued on the control strip |
| `shell_link_x4` | 4 | any | flat | Join the bridge to the cheeks, inside |
| `grip_ring_x2`, `grip_collar_x2`, `grip_nozzle_x2` | 2 each | red, silver, silver | flat / upright | Glued on the grips (the ring and collar slip over its flanges, 0.25 mm clearance) |

### Skin (v0.5, superseded)

`SKIN_V05=1 tools/export_stl.sh` still exports it. Bolt-on shells; nothing in this table carries a load or touches a moving part.
With the skin you don't print `pod_lid_*`: the skirt and top plate replace it.
Print rules kept: walls ≥ 2.4 mm, overhangs ≤ 45°, details on the face that
prints up, no supports.

| File | Qty | Material | Supports | Notes |
|---|---|---|---|---|
| `skin_pod_skirt_right` / `_left` | 1 + 1 | blue PLA / PETG | no | Prints the right way up; the 31° faceted walls are self-supporting. 3 walls, 15 % infill. |
| `skin_pod_top_right` / `_left` | 1 + 1 | grey PLA | no | Flat side down |
| `skin_pod_armour_A_x2` | 2 | blue PLA | no | Outer face up. Right pod front + left pod back. |
| `skin_pod_armour_B_x2` | 2 | blue PLA | no | Mirror image of A: right pod back + left pod front |
| `skin_console_front` | 1 | grey PLA | no | Outer face up |
| `skin_console_hood` | 1 | grey PLA | no | Base down; the brow is a 45° overhang |
| `skin_escutcheon_x4` | 1 + 2 (+1 spare) | red, grey PLA | no | Square surrounds for CIRCLE, VIEW and START; each is clamped under its button's flange, no glue |
| `skin_escutcheon_dpad` | 1 | amber PLA | no | One cross-shaped surround for the four D-pad buttons |
| `skin_grip_collar_x2`, `skin_grip_ring_x2` | 2 each | silk silver PLA | no | Slip over the grip's outer and inner flanges (0.25 mm radial clearance), glued |
| `skin_grip_cap_x2` | 2 | red PLA | no | Glued on the grip's outer end |
