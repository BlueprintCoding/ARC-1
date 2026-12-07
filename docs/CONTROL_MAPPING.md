# Control mapping: flying it like a real podracer

## How a podracer is piloted (Episode I)

A podracer is a small cockpit towed by two huge engines. The pilot holds
**one throttle lever per engine**:

- **Push both levers forward** → both engines pull harder → faster.
- **Push one lever further than the other** → that engine pulls harder → the
  pod swings toward the *other* side. Left lever ahead = turn right.
- **Pull the levers back** → engines throttle down / air brakes → slow down.

There's no steering wheel. You steer with the **difference** between your two
hands. ARC-1 copies that, and puts the remaining game actions on the grips
and on a small console between the levers.

![lever travel](img/motion.jpg)

## Physical control → what the PC sees

The PC sees an **Xbox 360 controller** (XInput), which every PC game supports.
The PS5 name is in brackets because that is what your current bindings use.

| You do this | Game receives | Game action |
|---|---|---|
| Both levers forward, up to the gate | **RT** (R2), 0–100 % | Thrust |
| **Both** levers pushed through the gate | **A** (Cross ✕) held | Afterburner on (stays on while at least one lever is past the gate: ease one back to steer) |
| **Both** levers back under the gate | releases **A** | Afterburner off; push both through again to relight it |
| **Both thumb buttons** held (pitch hold) | thrust / brake frozen, levers on **Left stick Y** | Keeps the current speed; the lever position becomes the pitch, like the twist grips: front stop = full nose down, idle = level, back stop = full nose up. Let go of either button: normal thrust again. Neither thumb button reaches the game in this mode |
| Left lever ahead of right / right ahead of left, anywhere in the travel | **Left stick X** | Yaw right / left (also in the afterburner zone) |
| Roll a grip forward / back (wrist twist) | **Left stick Y** | Pitch, from the grip twisted furthest |
| Right grip, thumb button (or the pedal) | **LT** (L2), 100 % | Air brake |
| Right grip, index trigger | **R3** | Arm / disarm the Bluejet (ramjet) |
| Left grip, thumb button | **X** (Square □) | Drift / Kinetic / Knife edge |
| Left grip, index trigger | **LB** (L1) | Trigger selected ability |
| Console: ARM toggle switch, flip up / down | **X** (Square □) / **A** (Cross ✕), one press per flip | Pre-race checks |
| Console: 4 arcade buttons | **D-pad** | Ability select / menus |
| Console: START | **Start** (Options) | Pause / menu |
| Console: CIRCLE | **B** (Circle ○) | Menu back |
| Console: tap VIEW | **Back** (Create) | — |
| AUX input (optional button / foot switch) | **RB** (R1) | — |
| Game rumble | Left / right grip motors | Heavy rumble in the left handle, light rumble in the right |

### SHIFT layer: hold VIEW

A gamepad has more buttons than the console, so **VIEW is also a shift key**.
Hold it and the console buttons send the rest:

| Hold VIEW + | Game receives | Typical use |
|---|---|---|
| UP | **Y** (Triangle △) | |
| DOWN | **Right stick down** | Look back |
| LEFT / RIGHT | **Right stick left / right** | Look left / right |
| CIRCLE | **L3** | |
| START (3 s) | — | **Calibrate** (see below) |

A short tap on VIEW on its own still sends Back. Each button keeps the layer it
was pressed in until you release it, so letting go of VIEW early never sticks
a button. The grip buttons do the same thing in both layers. Change any of
this in `MAP_NORMAL` / `MAP_SHIFT` in `config.h`.

### Lever travel

```
          back stop   idle detent                    gate          front stop
  lever:  |-- brake --|----------- thrust -----------|| afterburner |
           -15°        0°                             40°           50°
  L2:      100% ... 0%  0
  R2:                   0 ......................... 100% .... 100%
  boost:                                              ......  held
```

**Afterburner gate.** At 40° the lever meets a wall: a spring-loaded roller
climbs a step on the arm. Push through it and you're in the afterburner zone:
thrust stays at 100 % and the game gets **boost** (Cross / A). Let go and the
gate spring pushes the lever back to the gate, then the thrust spring takes it
to idle. The gate preload is the M5 screw at the end of the housing under each
arm: in for a harder wall, out for a softer one.

- Either lever through the gate boosts (`AB_NEED_BOTH = false`), so you can
  boost while steering with the other hand. Set it to `true` to need both.
- `AB_MODE_HOLD` (the default) holds boost while the lever is through;
  `AB_MODE_TAP` sends one short press each time you go through, for games
  that want that. Galactic Racer boosts while the button is held, so keep
  HOLD.
- **Ramjet:** in Galactic Racer the ramjet uses the same boost button once it
  is armed with R3. Flip the ARM switch up (the ARMED LED lights), then push
  through the gate: the afterburner fires the ramjet. Flip it down to disarm.
- **ARM switch:** a latching toggle, but the game wants a press, so the
  firmware sends one 80 ms R3 press on every flip, up or down
  (`ARM_IS_TOGGLE`, `ARM_PULSE_MS`). Its position at power-on sends nothing.
  If the game ever disarms by itself while the switch is up, **hold VIEW and
  flip the switch**: with VIEW held a flip only re-aligns it, no press is sent.
  With the v0.5 push button under the red flip cover, set `ARM_IS_TOGGLE =
  false`.
- Boost turns on 2.5° past the gate and off under 1°, so resting against the
  wall never flickers it.
- Past the gate, a lever counts as "at the gate" for steering: pushing one
  engine into the afterburner doesn't swerve the pod.
- The thumb and index boost buttons still work, for short boosts without
  moving your hands.

The hard stops are the two drive pins hitting the ends of their slots in the
10 mm outer wall. However hard you yank a lever, the load goes from the arm
into the wall, never through the pivot thread or the sensor coupler.

Let go and both levers **spring back to idle** by themselves:

- **Idle click.** A spring-loaded roller drops into a notch at idle. You feel
  a click going from idle to thrust or brake, and coming back.
- **Thrust is light.** A soft spring, so holding full thrust through a long
  race isn't tiring (about 3 N at the grip).
- **The gate is a wall.** About 5–7 N more to push through at 40°.
- **Brake pushes back.** The brake spring is about 4× stiffer, so you feel a
  click and then real resistance trying to return the lever to idle.
- Both springs are pre-loaded, so leaving idle takes a small break-out force
  and idle is always exactly the same spot. Turn the M5 screws on the front
  and back of each pod to adjust them. Lever travel is set in
  `cad/params.scad` (`lever_fwd`, `lever_gate`, `lever_back`) and in
  `config.h` (`LEVER_FWD_DEG`, `LEVER_GATE_DEG`, `LEVER_BACK_DEG`); keep them
  the same.

**Friction mode (optional).** If you'd rather the thrust stayed where you
leave it, like a real throttle quadrant, take the thrust spring and plunger
out and fit the TPU `friction_ring` in place of the M8 washer between arm and
pod. Tighten the coupler to set how stiff it is. The brake spring stays, so
the brake still snaps back to idle. Don't just remove the thrust spring
without the ring: the grip is above the pivot, so the lever would fall
forward to the stop.

### Mixing rules (firmware)

Each lever is read as an **angle**: −15° (full brake) … 0 (idle) … +40° (full thrust, the gate) … +50° (afterburner stop).

| Output | Formula | Notes |
|---|---|---|
| Thrust (RT) | `max(L, R)` (default) or `avg(L, R)`, as a fraction of 40° (the gate) | `THRUST_MODE` in `config.h`. *Max* lets you keep full speed while you steer by pulling one lever back. *Avg* is closer to a real pod. |
| Yaw (LX) | `(angle L − angle R) / 38.5° × YAW_GAIN` over the whole travel, then deadzone, expo, `YAW_MIN_OUT`, smoothing | Uses the **angle**, so 5° of mismatch steers the same in thrust, behind idle and in the afterburner zone. Full yaw at ~36° apart (gain 1.07). Any yaw starts at `YAW_MIN_OUT` (0.22) to jump the game's own stick deadzone. |
| Brake (LT) | the air brake (right thumb, `AIRBRAKE_LEVEL`) or the pedal | The levers' back zone doesn't brake any more (`LEVER_BRAKE_ENABLED = false`): it steers, and both back cancel the afterburner. |
| Afterburner (A) | `AB_MODE_LATCH`: on when both levers pass the gate by 2.5°, off when both are 5° behind idle (`AB_CANCEL_DEG`) | `AB_NEED_BOTH = true`. Thrust stays 100 % past the gate. |
| Pitch (LY) | the grip twisted furthest | One hand or two feels the same, and two grips never add up to double speed. Use the game's *invert Y* option or `INVERT_PITCH` to flip it. |

Every lever has a ±0.9° dead band around the idle click
(`LEVER_IDLE_DEADZONE_DEG`), the same on both sides. Full thrust, full brake
and full pitch are reached 3 % before the hard stop (`CAL_END_MARGIN`), so
100 % is always reachable.

### Tuning

Tune it live, in game: board on the debug build, `tools/virtual/run.bat --serial COM7`. The
emulator remixes the yaw on the PC with sliders (gain, deadzone, expo, game deadzone jump,
smoothing, idle dead band); *Save to config.h* makes them the defaults, then flash. It also has
*Calibrate levers* (move freely, check, Save + flash), *Record raw data* (asks for a comment),
*Find the game's deadzone* and *M* to mark a good setting in the log (`tools/virtual/logs/`).
Settings found on 2026-11-01: gain 1.07, deadzone 0.01, expo 0.1, min output 0.22 (Galactic
Racer's stick deadzone), smoothing 0, idle dead band 0.9°.

Everything lives in `firmware/PodWheel/config.h`:

- Too twitchy in turns? Lower `YAW_GAIN` (1.2) or raise `YAW_EXPO` (0.5).
- Hard to hit full yaw? Raise `YAW_GAIN` (2.0).
- Want sim feel? Set `THRUST_MODE = THRUST_MODE_AVG`.
- If the levers feel jittery at idle, raise `LEVER_IDLE_DEADZONE_DEG`.

### Twist cross-talk

The grip turns on an axis parallel to the lever pivot. When you roll a grip,
some of that twist pushes on the lever, and one-handed pitch can then steer
a little. Two things limit it:

1. **Soft twist springs** (see the BOM): the lighter the centring, the less
   twist reaches the lever.
2. **Firmware correction** `TWIST_TO_LEVER_DEG_L/R`. To measure it, flash the
   debug build (ordinary Leonardo board) and open the serial monitor. Hold the
   left lever steady at about half thrust and roll the left grip fully
   forward. The `deg` value moves by a few degrees: write that into
   `TWIST_TO_LEVER_DEG_L`. Do the same on the right. The correction only acts
   off the idle click, because on the click the lever can't move.

### Calibration

1. Hold **VIEW**, then press and hold **START** too, for 3 seconds. The LED
   blinks fast and both grips buzz once. (VIEW first, so START never reaches
   the game.)
2. Push **both levers** all the way forward and all the way back.
   **Twist both grips** fully in both directions (and press the pedal, if you
   have one).
3. Let go of everything: the levers spring back to idle. Press **START**.

- **One buzz** = saved.
- **Three buzzes and a flicker** = not saved. An axis didn't move far enough,
  or a lever wasn't resting on idle when you pressed START. Move it again and
  press START again. The debug build prints which axis.
- **CIRCLE** cancels and keeps the old calibration (two buzzes). So does
  doing nothing for 90 seconds.

A slow-blinking LED means the controller has never been calibrated. It still
works with rough default values.

### Pre-flight check

Before a race, with both levers at idle, press the D-pad **UP → RIGHT → DOWN →
LEFT**, each within about a second of the last. The ARMED LED blinks three
times and both grips buzz:

- **one buzz:** all good (console buttons answering, controller calibrated);
- **three buzzes:** the console's PCF8574 isn't answering (check its wiring and
  `PCF_ADDR`), or the controller has never been calibrated.

The D-pad presses still reach the game as ordinary taps, so do it in a menu or
the lobby. `PREFLIGHT_ENABLED` / `PREFLIGHT_GAP_MS` in `config.h`.

### In-game setup

1. Plug ARC-1 in **before** launching the game.
2. If the game is launched through Steam and Steam Input is on, Steam should
   show ARC-1 as an "Xbox 360 Controller". The bindings above work with
   default controls, so no remapping should be needed.
3. Use the game's own settings to set analog deadzones to minimum. ARC-1
   already filters the signal.
4. The Bluejet arm is a toggle in the game: one R3 press arms it, the next
   disarms it. The ARM switch sends one press per flip and the ARMED LED shows
   the switch position; if the two ever disagree, re-align the switch with
   VIEW held (see above).

### DirectInput games and sims

XInput merges LT and RT into **one** axis for games that read DirectInput,
so thrust and brake cancel out there. For those games, flash the
ordinary **Arduino Leonardo** build instead. Windows then sees an
"Arduino Leonardo" game controller with every axis separate:

| HID axis | Value |
|---|---|
| X | Yaw |
| Y | Pitch (forward = up) |
| Z | Thrust (−100 % … +100 %) |
| Rz | Brake |
| Rx / Ry | Left / right lever on its own, for games that mix the engines themselves |

Buttons 1–10 follow the Xbox order (A, B, X, Y, LB, RB, Back, Start, L3, R3),
11–14 are the right-stick directions, and the D-pad is a hat switch. The
same build prints the debug line on the serial monitor. It has no rumble,
because DirectInput force feedback isn't supported.
