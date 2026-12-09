# Wiring

Everything runs at 5 V from USB. Buttons are wired **input → button → GND**.
Grip buttons use the board's internal pull-ups. The 8 console buttons go
through one **PCF8574 I2C port expander** module, which has its own pull-ups.

Why the expander: without it, the board has no pins left, and the D-pad would
sit on pins 2/3, which are the I2C bus (the AS5600 encoders and the OLED). The
PCF8574 sits on that same bus, so 8 buttons cost 2 shared wires and pins 14,
15 and 16 stay free.

The board is an **Arduino Micro** or a **Pro Micro** (same ATmega32U4 chip,
same pin numbers). On the Arduino Micro, pins 14 / 15 / 16 are labelled
MISO / SCK / MOSI.

## Pro Micro pin map

| Pin | Connects to | Source | Output |
|---|---|---|---|
| A0 | Left lever wiper (pot, or AS5600 OUT) | left harness | Thrust/brake/yaw. A4 on an Arduino Micro; the Pro Micro has no A4 pin (`PIN_LEVER_L` in `config.h`) |
| A1 | Right lever pot wiper | right harness | Thrust/brake/yaw |
| A2 | Left twist pot wiper | left harness | Pitch |
| A3 | Right twist pot wiper | right harness | Pitch |
| 4 (A6) | Brake pedal pot wiper, *optional* | pedal | Brake |
| 6 | Right grip thumb | right harness | A / Cross: boost |
| 0 | Right grip trigger | right harness | A / Cross: boost |
| 7 | Left grip thumb | left harness | X / Square: drift |
| 8 | Left grip trigger | left harness | LB / L1: ability |
| 5 | AUX: spare button or foot switch, *optional* | — | RB / R1 |
| 2 / 3 | I2C SDA / SCL: PCF8574 (console buttons), and the optional TCA9548A (AS5600 levers) and OLED | console | |
| 14 / 15 / 16 | free | | |
| 1 | LED anode via 330 Ω (cathode to GND) | console | Status / ARMED |
| 9 | 1 kΩ → NPN base, left motor driver | left harness | Haptics, heavy rumble |
| 10 | 1 kΩ → NPN base, right motor driver | right harness | Haptics, light rumble |
| VCC | 5 V bus | | |
| GND | GND bus | | |

> **Pro Micro "RAW" vs "VCC":** use **VCC**, which is the regulated 5 V. Some
> 3.3 V Pro Micro clones exist. Buy the 5 V / 16 MHz version.

Every pin is mapped in `firmware/PodWheel/config.h`, and so is what each
button sends (`MAP_NORMAL` / `MAP_SHIFT`).

## Console: PCF8574 module

```
 PCF8574 module           board / buttons
   VCC ─────────────────── 5 V
   GND ─────────────────── GND
   SDA ─────────────────── pin 2
   SCL ─────────────────── pin 3
   P0 ── UP ──┐   P4 ── ARM ────┐
   P1 ── DOWN ┤   P5 ── START ──┤
   P2 ── LEFT ┤   P6 ── CIRCLE ─┤
   P3 ── RIGHT┘   P7 ── VIEW ───┴── each button's other leg to GND
```

- No resistors: the PCF8574 has weak pull-ups on every input.
- **v0.6 shell:** the console buttons sit in the shell's cheeks (D-pad left;
  Circle, View, Start right), the ARM toggle and the LED on its control strip,
  the OLED behind its screen. Run their wires into the console through the
  three slots of the v0.6 console lid, with a connector in the harness so the
  shell lifts off. The wiring to the PCF8574 and the Pro Micro is unchanged.
- **ARM** is the v0.6 toggle switch: its common to GND, one throw (the one
  that closes when the lever is UP) to P4. With the v0.5 push button, wire it
  like the others and set `ARM_IS_TOGGLE = false`.
- Leave the address jumpers (A0–A2) at their default (all to GND). A plain
  **PCF8574T** module (e.g. HW-171) answers at **0x20**, the firmware's default.
  A **PCF8574AT** answers at 0x38: set `PCF_ADDR = 0x38` in `config.h`.
- Most modules already have I2C pull-up resistors on SDA/SCL. Don't add more.
- If you wire a button to a different input, change `PCF_ORDER` in `config.h`.
- If the module is missing or miswired, the console buttons read as released
  and the LED double-blinks.

## Lever harness

Each side has one harness of **8** thin stranded wires. The rainbow ribbon
cable from the BOM (28 AWG, 10 colours) is ideal: peel off a 10-wire strip
(one full colour cycle), keep the 8 colours below, and pull the two spare
wires off. Ribbon wire is finely stranded and flexes well. Solid-core wire
would break at the pivot after a few weeks.

| Wire | Signal |
|---|---|
| orange | **+5 V for the pots only**: one outer leg of both pots |
| red | +5 V for the haptic motor (+) |
| black | GND: other outer leg of both pots + both grip buttons |
| yellow | lever pot wiper |
| green | twist pot wiper |
| blue | thumb button |
| white | trigger button |
| purple | haptic motor (−) → driver transistor |

**Prototype 1, right harness (as built 2026-10-19):** **purple is the twist pot's GND**
(outer leg) and **black is GND for the two buttons only**. Both go to GND at the
Arduino. Red is insulated and unused. Before adding haptics, join the pot's GND to
black inside the head to free purple for the motor (−).

**Why the pots get their own 5 V wire:** the motor pulls up to about 100 mA
through its supply wire. If the pots shared it, every rumble would wobble the
pot reference by a few mV. The brake zone has few counts, so that shows up as
brake flicker. Join orange and red only at the Pro Micro's VCC pin.

At the Pro Micro end, solder a **100 nF capacitor from each pot wiper (A0–A3)
to GND**. Together with the 4× oversampling in the firmware, this keeps
the readings still.

The route from the grip to the Pro Micro:

```
 grip head ──► down the peg bore ──► channel inside the arm ──► exits the arm's
 inner face near the pivot ──► through the arc slot in the pod's outer wall
 (the slot follows the wire as the lever moves) ──► inside the pod, the lever
 pot joins the harness ──► through the Ø20 hole in the pod/console joint ──►
 Pro Micro
```

Leave about 40 mm of slack inside the grip head so the grip can twist. The
wire crosses the 1.6 mm gap between the arm and the pod at the same spot it
leaves the arm, and the arc slot moves with it, so no external loop is needed.
Leave 50 mm of slack inside the pod instead. Thread the harness through the
arm **before** you fit the head.

It doesn't matter which outer pot leg goes to +5 V. Calibration handles
direction for the levers. For the grips, flip `INVERT_TWIST_L/R` in
`config.h` if pitch is backwards.

## Haptic drivers (×2)

```
 pin 9 (left) / pin 10 (right) ──[1kΩ]──► B  NPN (S8050 / 2N2222)
                                         E ──► GND
                                         C ──► purple wire ──► motor (−) ─┬─ 1N4148 (band to +5V)
                                 +5V ──► red wire ────────► motor (+) ────┘
                                         100 nF across the motor pins, at the motor
```

The game's heavy rumble drives the left grip and the light rumble the right
grip, like the two motors of a gamepad. The default motor is a 10 × 2.7 mm
coin motor (`motor_type = "coin"` in `cad/params.scad`); a 6 × 12 mm
cylinder motor also fits (`"erm"`). The firmware runs the PWM at 31 kHz,
above hearing, so the motors don't whine. Small motors don't start at low
duty, so any rumble starts at `HAPTIC_MIN` and is capped at `HAPTIC_MAX`.
That cap keeps a 3 V motor safe on 5 V. The motors stop when the PC sleeps.
Twist the purple and red wires together along the arm.

## Optional: AS5600 magnetic encoders for the levers

A pot rests on the same spot of its track (idle) all the time, and wears
there. An AS5600 reads a magnet without touching it. It also gives about
3× the resolution: 170 steps of brake instead of 50.

Every AS5600 has the same I2C address (0x36), so the two go behind a
**TCA9548A** multiplexer:

```
 Pro Micro 2 (SDA) ─┬─ TCA9548A SDA          TCA9548A SD0/SC0 ─ left  AS5600 SDA/SCL
 Pro Micro 3 (SCL) ─┼─ TCA9548A SCL          TCA9548A SD1/SC1 ─ right AS5600 SDA/SCL
                    └─ OLED SDA/SCL (optional, same bus)
 TCA9548A A0/A1/A2 → GND (address 0x70), VIN → 5 V, GND → GND
 Each AS5600: VCC → 5 V, GND → GND, DIR → GND, OUT not connected
```

Most AS5600 and TCA9548A boards already have I2C pull-ups. Use 4 wires
(5 V, GND, SDA, SCL) per AS5600, twisted SDA with GND and SCL with GND.

Mechanically: print `coupler_as5600_*` (magnet pocket instead of the pot
socket) and `as5600_plate_x2`. Then set `LEVER_SENSOR SENSOR_AS5600` in
`config.h`. See [ASSEMBLY.md](ASSEMBLY.md#1-side-pods-and-pivots-2-mirrored).

If a magnet isn't detected or the bus fails, the LED double-blinks, and the
debug build prints `[SENSOR FAULT]`.

## Optional: brake pedal

Any pedal with a pot (old racing-wheel pedals are cheap): outer legs to the
pot 5 V wire and GND, wiper to pin 4 (A6). Set `PEDAL_ENABLED = true` and
recalibrate. Brake is then whichever is larger, the levers or the pedal.
