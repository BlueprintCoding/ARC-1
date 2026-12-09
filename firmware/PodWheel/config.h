// PodWheel - user configuration
// Everything you may want to tweak lives in this file.
#pragma once
#include <Arduino.h>
#include "types.h"

// ---------------------------------------------------------------------------
// Lever sensors
//   SENSOR_POT    : 10k pots on A4/A1 (default, cheapest)
//   SENSOR_AS5600 : AS5600 magnetic encoders on I2C behind a TCA9548A
//                   multiplexer. No wear at idle, ~3x the resolution.
// The twist grips and the pedal always use pots.
// ---------------------------------------------------------------------------
#define SENSOR_POT    1
#define SENSOR_AS5600 2
#define LEVER_SENSOR  SENSOR_POT

const uint8_t TCA_ADDR       = 0x70;  // TCA9548A, A0..A2 to GND
const uint8_t AS5600_ADDR    = 0x36;  // fixed - hence the multiplexer
const uint8_t TCA_CH_LEVER_L = 0;
const uint8_t TCA_CH_LEVER_R = 1;

// Electrical travel of the pots. Only used for the default calibration and the sanity checks:
// the calibration file / VIEW + START map the real ends of travel. Measured 2026-10-24 on the
// right lever: 1134 counts between the hard stops, 65 deg apart -> ~235 deg (sold as 270).
const float POT_DEG = 235.0f;

// ---------------------------------------------------------------------------
// Pin map (Pro Micro / Leonardo, ATmega32U4). See docs/WIRING.md
// All buttons are wired input -> button -> GND.
// ---------------------------------------------------------------------------
// Analog: 10k linear pots, outer legs to the pot 5 V wire / GND, wiper to the pin
const uint8_t PIN_LEVER_L = A0;   // left engine throttle lever (A4 on an Arduino Micro: the Pro Micro has no A4 pin)
const uint8_t PIN_LEVER_R = A1;   // right engine throttle lever
const uint8_t PIN_TWIST_L = A2;   // left grip twist (pitch)
const uint8_t PIN_TWIST_R = A3;   // right grip twist (pitch)
const uint8_t PIN_PEDAL   = A6;   // = pin 4. Optional brake pedal (pot)
const bool    TWIST_L_ENABLED = true;
const bool    TWIST_R_ENABLED = true;
const bool    PEDAL_ENABLED = false;

// Grip buttons and spares, straight to the Pro Micro (internal pull-ups)
const uint8_t PIN_BOOST     = 6;  // right grip thumb
const uint8_t PIN_DRIFT     = 7;  // left grip thumb
const uint8_t PIN_ABILITY   = 8;  // left grip trigger
const uint8_t PIN_TRIGGER_R = 0;  // right grip trigger
const uint8_t PIN_AUX       = 5;  // spare input: a foot switch or an extra panel button

// Console buttons: one PCF8574 I2C port expander module on pins 2 (SDA) / 3 (SCL),
// shared with the AS5600 encoders and the OLED. 8 buttons on 2 wires, and its
// inputs have built-in pull-ups. Pins 14, 15 and 16 stay free.
// Modules with a PCF8574AT answer at 0x38, plain PCF8574T ones at 0x20.
const uint8_t PCF_ADDR = 0x20;   // prototype 1: plain PCF8574T module (A0-A2 jumpers to GND)
// Button on each PCF8574 input P0..P7
const ButtonId PCF_ORDER[8] = {
  BT_UP,     // P0
  BT_DOWN,   // P1
  BT_LEFT,   // P2
  BT_RIGHT,  // P3
  BT_ARM,    // P4
  BT_START,  // P5
  BT_CIRCLE, // P6
  BT_VIEW,   // P7
};

// Outputs
const uint8_t PIN_LED = 1;  // status LED (+ 330R)
// In play the LED shows ARMED (steady). Armed with the afterburner lit, it blinks fast; a thumb
// button held, slowly; a click on a grip trigger gives one blink, then the armed state again.
const uint16_t LED_AB_HALF_MS      = 60;    // afterburner: 60 ms on / 60 ms off
const uint16_t LED_THUMB_HALF_MS   = 400;   // a thumb button held: 400 ms on / 400 ms off
const uint16_t LED_TRIGGER_MS      = 150;   // trigger click: one blink this long
// LED brightness, 0..100 %, until one is saved from the bench app (tools/benchview)
const uint8_t LED_BRIGHTNESS = 50;
// Haptics: one vibration motor in each grip, through an NPN transistor.
// Fixed to pins 9 and 10: both are on Timer1, which runs at 31 kHz so the
// motors don't whine. The game's heavy rumble goes to the LEFT grip, the
// light one to the RIGHT grip.
const uint8_t PIN_HAPTIC_L = 9;
const uint8_t PIN_HAPTIC_R = 10;

// ---------------------------------------------------------------------------
// Buttons -> pad
// Hold VIEW to use the SHIFT layer. A short tap on VIEW alone sends
// Back (Create). A button keeps the layer it was pressed in until released.
// PS names: A = Cross, B = Circle, X = Square, Y = Triangle, LB/RB = L1/R1,
//           L3/R3 = stick clicks, BACK = Create, START = Options.
// Hold VIEW + START for CAL_HOLD_MS to calibrate (START does nothing in SHIFT).
// ---------------------------------------------------------------------------
const Out MAP_NORMAL[BT_COUNT] = {
  O_NONE,    // BOOST      right thumb = air brake (AIRBRAKE_LEVEL on L2); boost is the gate
  O_X,       // DRIFT      drift / kinetic / knife edge
  O_LB,      // ABILITY    trigger ability
  O_R3,      // TRIGGER_R  Bluejet / ramjet toggle (index finger)
  O_RB,      // AUX
  O_UP,      // UP         ability select / menus
  O_DOWN,    // DOWN
  O_LEFT,    // LEFT
  O_RIGHT,   // RIGHT
  O_NONE,    // ARM        toggle: up = Square, down = Cross (ARM_UP_OUT / ARM_DOWN_OUT)
  O_START,   // START
  O_B,       // CIRCLE     menu back
  O_NONE,    // VIEW       = SHIFT (tap = BACK)
};
const Out MAP_SHIFT[BT_COUNT] = {
  O_NONE,    // BOOST      air brake
  O_X,       // DRIFT
  O_LB,      // ABILITY
  O_R3,      // TRIGGER_R
  O_RB,      // AUX
  O_Y,       // UP         Triangle
  O_RS_DOWN, // DOWN       look back
  O_RS_LEFT, // LEFT       look left
  O_RS_RIGHT,// RIGHT      look right
  O_NONE,    // ARM        (toggle, see ARM_UP_OUT / ARM_DOWN_OUT)
  O_NONE,    // START      (VIEW + START = calibration)
  O_L3,      // CIRCLE
  O_NONE,    // VIEW
};
const uint16_t VIEW_TAP_MS = 400;  // VIEW released sooner than this, alone = BACK

// ARM input. true = a latching toggle switch: every flip sends ONE short press,
// ARM_UP_OUT when flipped up, ARM_DOWN_OUT when flipped down (Square / Cross,
// for the pre-race checks). The Bluejet / ramjet (R3) is on the right trigger.
// The position at power-on sends nothing.
// With VIEW held a flip sends nothing (moves the switch without a press).
// false = a momentary push button (held = pressed, as in v0.5).
const bool ARM_IS_TOGGLE = true;
const uint8_t ARM_PULSE_MS = 80;
const Out ARM_UP_OUT   = O_X;   // Square
const Out ARM_DOWN_OUT = O_A;   // Cross

// Pre-flight check: D-pad UP, RIGHT, DOWN, LEFT (each within PREFLIGHT_GAP_MS
// of the last) with both levers at idle. The ARMED LED blinks three times;
// both grips buzz once if all is well, three times if the console's PCF8574
// isn't answering or the controller has never been calibrated. The D-pad
// presses still reach the game (in a menu or lobby, they're harmless).
const bool PREFLIGHT_ENABLED = true;
const uint16_t PREFLIGHT_GAP_MS = 900;

// ---------------------------------------------------------------------------
// Axis direction. Lever direction is auto-detected during calibration
// (the brake zone is the short side of idle), so only the twist grips
// and the final pitch need manual flags.
// ---------------------------------------------------------------------------
const bool INVERT_TWIST_L = false;
const bool INVERT_TWIST_R = true;   // the right grip is mirrored
const bool INVERT_PITCH   = false;  // or use the in-game "invert Y" option

// ---------------------------------------------------------------------------
// Podracer mixing
// ---------------------------------------------------------------------------
// Lever travel, in degrees - keep in sync with cad/params.scad
// (lever_fwd / lever_gate / lever_back)
//   -15 ...... 0 ............... 40 ......... 50
//   brake    idle    thrust     gate  afterburner  front stop
const float LEVER_FWD_DEG  = 50.0f;   // front hard stop
const float LEVER_GATE_DEG = 40.0f;   // afterburner gate = 100 % thrust
const float LEVER_BACK_DEG = 15.0f;

// AFTERBURNER: push a lever through the gate to boost.
//   AB_OUT         what it sends (Cross / A = boost in Galactic Racer)
//   AB_MODE_HOLD   the button is held while the lever is past the gate
//   AB_MODE_TAP    one 100 ms press each time a lever goes through the gate
//   AB_MODE_TOGGLE each push through the gate switches it on / off; while on the button
//                  is held, so you can come back under the gate and steer normally
//   AB_MODE_LATCH  pushing through the gate switches it on (held, steer freely); pulling
//                  both levers back past AB_CANCEL_DEG at the same time switches it off
//   AB_MODE_ZONE   pushing through the gate switches it on; it stays on while at least one
//                  lever is still past the gate, and goes off once both are back under it.
//                  Pushing both through again switches it back on
//   AB_NEED_BOTH false: either lever boosts; true: both must be through
// It switches on AB_ON_DEG past the gate and off again under AB_OFF_DEG,
// so resting against the gate never flickers it. Past the gate thrust stays at
// 100 %, but the levers keep steering: the gap between them is yaw everywhere.
#define AB_MODE_HOLD 1
#define AB_MODE_TAP  2
#define AB_MODE_TOGGLE 3
#define AB_MODE_LATCH  4
#define AB_MODE_ZONE   5
const uint8_t AB_MODE      = AB_MODE_ZONE;
const bool    AB_NEED_BOTH = true;    // both levers through the gate to toggle it
const Out     AB_OUT       = O_A;
const float   AB_ON_DEG    = 2.5f;
const float   AB_OFF_DEG   = 1.0f;
const float   AB_CANCEL_DEG = 5.0f;   // AB_MODE_LATCH: both levers this far behind idle = afterburner off

// The levers' back zone (behind idle) brakes when true. false: braking is the air brake
// (right thumb) and the pedal; pulling the levers back only steers and cancels the afterburner.
const bool LEVER_BRAKE_ENABLED = false;

// THRUST (R2):  MAX  -> the most-forward lever sets thrust, so you keep full
//                       speed while steering with the other lever (arcade).
//               AVG  -> average of both engines (closer to a real pod).
#define THRUST_MODE_MAX 1
#define THRUST_MODE_AVG 2
const uint8_t THRUST_MODE = THRUST_MODE_MAX;

// YAW (left stick X) comes from the difference in lever ANGLE, so 5 deg of
// mismatch steers the same whether the levers are in thrust or in brake.
// Full yaw when the levers are LEVER_GATE_DEG / YAW_GAIN apart (25 deg at 1.6).
// Left engine ahead of the right one -> pod turns right, like Anakin's pod.
const float YAW_GAIN     = 1.07f;
const float YAW_DEADZONE = 0.01f;  // ignore tiny lever mismatches
const float YAW_EXPO     = 0.10f;  // 0 = linear, 1 = very soft center
const float YAW_MIN_OUT  = 0.22f;   // the game ignores small stick values (its own deadzone): any yaw
                                   // starts at this much, so the first degree of lever gap already turns
const float YAW_SMOOTH_MS = 0.0f;  // low-pass on the yaw output, time constant in ms (0 = off): softens hand jitter

// PITCH (left stick Y) = the grip twisted furthest.
// Each grip twists on its own; the grip twisted FURTHEST sets the pitch, so
// one hand or two feels the same and two grips never add up to double speed.
const float PITCH_DEADZONE = 0.06f;
const float PITCH_EXPO     = 0.25f;

// Dead band around the idle click, in degrees (same on both sides of idle).
const float LEVER_IDLE_DEADZONE_DEG = 0.9f;

// Twisting a grip pushes on its lever (the grip and the lever pivot are
// parallel axes). Degrees of lever movement caused by a FULL twist forward;
// the firmware subtracts it. Leave at 0 until you've measured it on your
// build (docs/CONTROL_MAPPING.md, "Twist cross-talk"). Only applied while
// the lever is off the idle click, where it can actually move.
const float TWIST_TO_LEVER_DEG_L = 0.0f;
const float TWIST_TO_LEVER_DEG_R = 0.0f;

// Optional brake pedal: brake = the larger of the levers and the pedal.
const float PEDAL_DEADZONE = 0.05f;

// AIR BRAKE: the right grip's thumb button (BT_BOOST) flaps the air brakes:
// brake (L2) goes to at least AIRBRAKE_LEVEL while it is held, whatever the levers do.
const float AIRBRAKE_LEVEL = 1.0f;

// PITCH HOLD: hold BOTH thumb buttons (air brake + drift) and the levers fly the nose instead
// of the engines. Thrust and brake stay where they were when the second button went down;
// the lever position is the pitch, like twisting the grips: front stop (+LEVER_FWD_DEG) = full
// nose down, idle = level, back stop (-LEVER_BACK_DEG) = full nose up. Levers at full push
// when the mode starts = full nose down at once. The lever furthest from idle wins, and the
// grips still work. Yaw stays on
// the lever difference. Let go of either button and the levers drive the engines again.
// The button still held after that stays silent until it is released, and neither thumb
// button reaches the game while in the mode (no air brake, no drift).
const bool     PITCH_HOLD_ENABLED   = true;
const uint16_t PITCH_HOLD_CHORD_MS  = 80;     // a lone thumb press waits this long for the other one
                                              // before braking / drifting (0 = acts at once)

// Analog smoothing, 0..1 (1 = no filtering). Each reading is already the
// sum of 4 samples.
const float SMOOTHING = 0.35f;

// Debug build: one status line every SERIAL_PRINT_MS (10 = 100 Hz, smooth enough to drive the
// virtual pad with tools/virtual --serial; benchview shows and logs 20 Hz of it).
const uint16_t SERIAL_PRINT_MS = 10;

// ---------------------------------------------------------------------------
// Calibration
// Two ways, the last one used wins:
//  * The calibration file, firmware/calibration.json (written by the bench app,
//    tools/benchview, or by hand), compiled in as calibration.h by
//    tools/cal_header.py. When a build carries a new file, the board takes it
//    over its saved calibration at power-up. It also holds each lever's gate
//    wall, so 100 % thrust and the afterburner follow the real gate.
//  * On the controller: hold VIEW + START for CAL_HOLD_MS (LED blinks fast,
//    grips buzz). Move every lever and grip (and the pedal) through its full
//    range, let the levers spring back to idle, release the grips, then press
//    START to save. CIRCLE cancels. The gate walls are kept from before.
// ---------------------------------------------------------------------------
const uint16_t CAL_HOLD_MS    = 3000;
const uint32_t CAL_TIMEOUT_MS = 90000;  // gives up (keeps the old values) after this
const float CAL_END_MARGIN    = 0.03f;  // 100 % is reached 3 % before the hard stop
const float CAL_MIN_FRACTION  = 0.5f;   // each lever side must move >= 50 % of its expected travel
const float CAL_RATIO_TOL     = 0.6f;   // brake/front ratio within +-60 % of 15/50 (catches a lever held off idle; the right
                                        // lever measured 20/46 = 0.43, past the old +-40 %)
const float TWIST_MIN_DEG     = 10.0f;  // each grip must twist at least this far both ways
const int16_t PEDAL_MIN_COUNTS = 300;   // of 4096

// ---------------------------------------------------------------------------
// Haptics
// Small ERM motors don't start below ~30 % duty, so any non-zero rumble
// starts at HAPTIC_MIN. HAPTIC_MAX limits a 3 V motor on 5 V.
// Set HAPTIC_MAX to 0 to switch haptics off.
// ---------------------------------------------------------------------------
const uint8_t HAPTIC_MIN = 80;
const uint8_t HAPTIC_MAX = 150;   // ~2.9 V average on 5 V: safe for 3 V coin motors (200 = ~3.9 V)
// The motors stop when the PC sleeps or the USB link drops. A game that
// crashes mid-rumble leaves the last value set: after this long with the
// exact same non-zero value, the motors stop until the game changes it.
// 0 = never.
const uint32_t RUMBLE_STUCK_MS = 60000;

// Debounce time for buttons
const uint8_t DEBOUNCE_MS = 5;
