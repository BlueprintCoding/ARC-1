# First prototype: plan, minimum BOM, print list

**Goal:** one working ARC-1 to test the mechanism, the feel and the firmware
in the game, at the lowest cost and with the fewest orders. It is the **light
build**: both levers, both grips and the console with the button panel and
the ARM toggle, **without the shell** (the shell comes once the mechanism is
proven). Haptics are left out too: the firmware runs the same without the
motors, and they can be added later without reprinting anything.

The full steps are in [BUILD_GUIDE.md](BUILD_GUIDE.md) (phases A–H and J);
this page is the scope, the shopping list and what to test.

## 1. Plan

| # | Step | What to check before going on |
|---|---|---|
| 1 | ~~Order the parts (§2)~~ **done 2026-10-11**; print the parts (§3) on the A1, one pod + one arm first | |
| 2 | Bench-test the electronics: flash the debug build, every pot and button on a breadboard ([BUILD_GUIDE D](BUILD_GUIDE.md#d-bench-test-the-electronics-before-building-anything)) | all 4 pots move, all 11 buttons and the toggle flip their bit |
| 3 | Test-fit the prints: a 608 bearing into each pod, the M8 bolt through the arm and coupler, a pot shaft into a coupler | firm thumb press for the bearings, no play on the bolt, the pot's grub screw bites |
| 4 | Build **one** pod and its lever (BUILD_GUIDE E) | the lever returns to idle and clicks; a clear wall at 40°; the brake end is stiffer |
| 5 | Build the second pod and both grips (E, F) | the grips centre after a twist; the twist doesn't move the lever |
| 6 | Console, join, wire, flash XInput, calibrate (G, H) | `joy.cpl` shows thrust, brake, yaw, pitch and every button; the pre-flight check gives one LED triple-blink |
| 7 | Mount it and race (J) | it doesn't slide at full brake; the ramjet arms with the toggle |
| 8 | Write down what to change | bearing / hole tolerances, spring feel, grease, ergonomics |

## 2. Minimum BOM

Only what the light build needs. Quantities are what one controller uses;
shops sell packs, so you get spares. *Not needed for the prototype:* the shell
(magnets, M3 × 30, M2 screws, OLED, extra feet) and the haptics (2 coin motors,
2 S8050 transistors, 2 × 1N4148, 2 × 1 kΩ, the stripboard driver).

### Electronics

| Qty | Part | Notes |
|---|---|---|
| 1 | Arduino Micro (or Pro Micro, ATmega32U4, 5 V) | |
| 1 | USB-A → micro-USB cable, 1 m, **data** | |
| 4 | Pot 10 kΩ linear, WH148, 16 mm, **15 mm shaft**, 270° | 2 levers + 2 grips |
| 11 | 16 mm momentary push button (+1 spare) | 4 on the grips, 7 on the panel (D-pad, START, VIEW, CIRCLE) |
| 1 | Mini toggle switch MTS-102 (SPDT ON-ON, M6 bushing) | ARM: common + one throw (`arm_bush_d` in `cad/params.scad` sets the hole) |
| 1 | PCF8574**A**T I2C module (address 0x38) | the 8 console inputs |
| 1 | 5 mm red LED + 330 Ω resistor | ARMED / status |
| 4 | 100 nF ceramic capacitor | one per pot wiper |
| 1 m | Ribbon cable, 28 AWG (10 wires) + heat-shrink | the lever harnesses |

### Springs

| Qty | Spring | Size | Rate | For |
|---|---|---|---|---|
| 2 (+1) | thrust (Tevema D11975) | 1.0 wire, 9 OD × 36 | 2.09 N/mm | thrust return |
| 2 (+1) | brake (D12347Q) | 1.4 wire, 10 OD × 34.4 | 6.48 N/mm | brake return |
| 2 (+1) | click (D11742) | 0.8 wire, 8.3 OD × 13 | 2.83 N/mm | idle click |
| 4 (+1) | twist (D21050) | 0.4 wire, 5.4 OD × 10.9 | 0.51 N/mm | grip centring |
| 2 (+1) | gate (D12098E) | 1.1 wire, 7.5 OD × 16 | 10.35 N/mm | afterburner gate |

### Mechanical

| Qty | Part | For |
|---|---|---|
| 4 | 608ZZ bearing (8 × 22 × 7) | lever pivots |
| 6 | 623ZZ bearing (3 × 10 × 4) | crank, click and gate rollers |
| 2 | M8 × 80 hex bolt, DIN 931, zinc-plated | pivot axles |
| 2 | M8 nyloc nut DIN 985, 2 M8 washers | coupler, arm |
| 4 | M4 × 35 socket head, **8.8 steel** (not stainless) | drive pins = hard stops |
| 4 | M3 × 12 socket head | grip head onto the arm (v0.7: 2 per side, through the neck into the arm's edges; replaces the M4 × 35 cross bolt) |
| 10 | M4 × 12 socket head + M4 nut | pods to the console (6), click and gate preload (4) |
| 2 | M5 × 25 + M5 nut | thrust preload |
| 2 | M5 × 35 + M5 nut | brake preload |
| 2 | M3 × 16 socket head | crank roller axles (threaded into the plate, no nut) |
| 4 | M3 × 10 socket head | click and gate roller axles (threaded through both cheeks) |
| ~30 | M3 × 10 / M3 × 12 | plunger pegs, lids, panel, head covers, retainers |
| 6 | M3 × 3 grub screw + Loctite 243 | pot shafts, coupler lock |
| 1 | Heavy damping grease ~350 Pa·s (Nyogel 767A, or a 300 000 cSt RC differential oil) | thrust and brake pistons |
| 12 | Self-adhesive rubber feet | under the pods and console |
| 2 | Screw clamp ~150 mm | desk mount on the ears |

### Where it's ordered (4 shops, all ordered 2026-10-11)

| Shop | What | Total |
|---|---|---|
| Bastelgarage | pots, 12 buttons, MTS-102 toggle, PCF8574, LED, resistors, capacitors, ribbon, heat-shrink, M3 screws and grubs, Loctite 243 | CHF 138.70 |
| Galaxus | Arduino Micro, USB cable, 6 × 623ZZ, 4 × 608ZZ, 2 clamps, Tamiya 300 000 cSt diff oil; **Bambu Lab A1 printer, 2 kg PETG HF grey, 1 kg TPU 95A black** | CHF 462.77 |
| Hornbach | M4 / M5 / M8 screws, nylocs, nuts, M8 washers, bumper feet; tools: HSS drill set 1–10 mm, 6 × 7 mm spanner, flat pliers | CHF 98.40 |
| Tevema (NL) | the 5 springs, 3/3/3/5/3 | EUR 98.06 incl. EUR 45 shipping to CH |

## 3. What to print: 41 pieces, 2 materials

Printed at home on a **Bambu Lab A1** (256 × 256 × 256 mm: every part fits,
nothing to split). `python tools/print_order.py --proto` collects the STLs in
`build/print_order_proto/` (one folder per material) with `print_order.csv` /
`README.md`: the quantity, walls, infill and orientation of each part. The same
zip works for a printing service, but quotes were high: 3DMuscio asked
CHF 521 for the PETG parts alone, mostly machine time on the two pods (37 h
each) and the console.

**Print order:** one pod and one arm first, and test-fit (plan step 3) before
printing the rest. Estimated 60–80 h of printing on the A1 for everything.

| Material | Pieces | Parts |
|---|---|---|
| **PETG grey** | 39 | 2 pods, 2 pod lids, 2 arms, 2 couplers, 2 cranks, 2 spacers, 2 thrust + 2 brake plungers, 8 spring seats, 4 click plungers, 2 grip heads, 2 head covers, 2 retainers, 2 motor sleeves, console, button panel, ARM guard |
| **TPU 95A black** | 2 | the grips |

About 1.45 kg of PETG (3DMuscio's slicer) and 0.1 kg of TPU. The arms
(5 walls, 40 %) and the cranks (100 %) carry the loads: set those per part in
the slicer.
