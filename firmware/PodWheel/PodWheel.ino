// PodWheel - Episode I style podracer controller for PC racing games
// MIT licence, see LICENSE
//
// Board: Pro Micro / Leonardo (ATmega32U4)
//  * "w/ XInput" board (ArduinoXInput_AVR core) -> the PC sees an Xbox 360
//    controller, which every PC game understands.
//  * Normal Arduino board -> HID gamepad with every axis separate (for
//    DirectInput games and sims, which merge the XInput triggers into one
//    axis), plus a debug print on the serial monitor at 115200 baud.
//
// Physical control -> pad output (see docs/CONTROL_MAPPING.md)
//   Both levers forward ............ R2  thrust
//   Lever angle difference ......... L-stick X  yaw
//   Grip twisted furthest .......... L-stick Y  pitch
//   Both levers behind idle / pedal  L2  brake
//   Buttons ........................ MAP_NORMAL / MAP_SHIFT in config.h

#include <EEPROM.h>
#include "config.h"
#include "calibration.h"   // generated from firmware/calibration.json by tools/cal_header.py

#include <Wire.h>

#if defined(USB_XINPUT)
#include <XInput.h>
#else
#include <HID.h>
#endif

extern volatile u8 _usbSuspendState;  // USBCore.cpp: copy of UDINT, SUSPI = the PC is asleep

// ---------------------------------------------------------------- axes ----

const uint8_t AXIS_PINS[AX_COUNT] = { PIN_LEVER_L, PIN_LEVER_R, PIN_TWIST_L, PIN_TWIST_R, PIN_PEDAL };

const uint16_t CAL_MAGIC = 0x5059;  // v0.8 layout: file id + gate walls
Calibration cal, calBackup;
bool calValid = false;

float filtered[AX_COUNT];
bool sensorFault = false;

static bool isLever(uint8_t ax) { return ax <= AX_LEVER_R; }
static bool axisUsed(uint8_t ax) {
  if (ax == AX_TWIST_L) return TWIST_L_ENABLED;
  if (ax == AX_TWIST_R) return TWIST_R_ENABLED;
  return ax != AX_PEDAL || PEDAL_ENABLED;
}

static float countsPerDeg(uint8_t ax) {
  if (isLever(ax) && LEVER_SENSOR == SENSOR_AS5600) return 4096.0f / 360.0f;
  return 4092.0f / POT_DEG;
}

// --------------------------------------------------------------- buttons --

const uint8_t DIRECT_PINS[] = { PIN_BOOST, PIN_DRIFT, PIN_ABILITY, PIN_TRIGGER_R, PIN_AUX };
const ButtonId DIRECT_BTNS[] = { BT_BOOST, BT_DRIFT, BT_ABILITY, BT_TRIGGER_R, BT_AUX };

bool btnState[BT_COUNT];
bool btnRaw[BT_COUNT];
bool btnShifted[BT_COUNT];     // layer latched when the button went down
bool btnMuted[BT_COUNT];       // held across a calibration: ignored until released
bool pitchHoldOn = false;      // both thumb buttons held: levers fly the pitch (PITCH_HOLD_*)
uint32_t btnChangedAt[BT_COUNT];
bool pressEdge[BT_COUNT];      // went down this loop
enum Mode : uint8_t { MODE_PLAY, MODE_CALIBRATE };
Mode mode = MODE_PLAY;
bool viewUsedAsShift = false;
uint32_t viewDownAt = 0, backPulseUntil = 0, armPulseUntil = 0;

// A deadline still ahead? Clears it once passed: a stale one would read as ahead again
// after millis() moves 2^31 ms (~24.8 days) on, and hold its output for that long.
static bool pending(uint32_t &until) {
  if (until && (int32_t)(until - millis()) > 0) return true;
  until = 0;
  return false;
}
Out armPulseOut = O_NONE;
static bool armToggle(uint8_t i) { return ARM_IS_TOGGLE && i == BT_ARM; }

// ------------------------------------------------------------ helpers -----

static float clampf(float v, float lo, float hi) { return v < lo ? lo : (v > hi ? hi : v); }

// Removes a deadzone around 0 and rescales so output still reaches +-1.
static float deadzone(float v, float dz) {
  if (fabs(v) <= dz) return 0.0f;
  float s = (fabs(v) - dz) / (1.0f - dz);
  return v > 0 ? s : -s;
}

// expo 0 = linear, 1 = cubic
static float expo(float v, float e) { return (1.0f - e) * v + e * v * v * v; }

static uint16_t calChecksum(const Calibration &c) {
  const uint8_t *p = (const uint8_t *)&c;
  uint16_t sum = 0;
  for (size_t i = 0; i < offsetof(Calibration, checksum); i++) sum = (sum << 1 | sum >> 15) ^ p[i];
  return sum;
}

// ------------------------------------------------------------- sensors -----

#if LEVER_SENSOR == SENSOR_AS5600
int16_t lastAngle[2];

// Raw 12-bit angle of a lever encoder; keeps the last good value on error.
static int16_t readAs5600(uint8_t ax) {
  bool ok;
  Wire.beginTransmission(TCA_ADDR);
  Wire.write(1 << (ax == AX_LEVER_L ? TCA_CH_LEVER_L : TCA_CH_LEVER_R));
  ok = Wire.endTransmission() == 0;
  if (ok) {
    Wire.beginTransmission(AS5600_ADDR);
    Wire.write(0x0B);                       // STATUS, RAW ANGLE hi, RAW ANGLE lo
    ok = Wire.endTransmission(false) == 0;
  }
  if (ok) ok = Wire.requestFrom(AS5600_ADDR, (uint8_t)3) == 3;
  if (ok) {
    uint8_t status = Wire.read(), hi = Wire.read(), lo = Wire.read();
    ok = status & 0x20;                     // MD: magnet detected
    if (ok) lastAngle[ax] = ((hi & 0x0F) << 8) | lo;
  }
  if (!ok) sensorFault = true;
  return lastAngle[ax];
}
#endif

// One reading on the common 0..4095 scale, before the AS5600 zero shift.
static int16_t sampleAxis(uint8_t ax) {
#if LEVER_SENSOR == SENSOR_AS5600
  if (isLever(ax)) return readAs5600(ax);
#endif
  int16_t v = 0;
  for (uint8_t i = 0; i < 4; i++) v += analogRead(AXIS_PINS[ax]);
  if ((ax == AX_TWIST_L && INVERT_TWIST_L) || (ax == AX_TWIST_R && INVERT_TWIST_R)) v = 4092 - v;
  return v;
}

static int16_t readRaw(uint8_t ax) {
  int16_t v = sampleAxis(ax);
#if LEVER_SENSOR == SENSOR_AS5600
  // shift so the calibrated travel sits around 2048 and never crosses 0/4095
  if (isLever(ax)) v = (v - cal.axis[ax].zero + 2048 + 4096) & 4095;
#endif
  return v;
}

static void resetFilter(uint8_t ax) { filtered[ax] = readRaw(ax); }

// ---------------------------------------------------------- calibration ---

static void loadDefaultCalibration() {
  // Good enough to play; calibrate for best results.
  for (uint8_t ax = 0; ax < AX_COUNT; ax++) {
    float c = countsPerDeg(ax);
    int16_t mid = 2048, zero = 0;
#if LEVER_SENSOR == SENSOR_AS5600
    if (isLever(ax)) zero = sampleAxis(ax);  // assume the levers rest on idle at power-up
#endif
    if (isLever(ax)) cal.axis[ax] = { zero, (int16_t)(mid - LEVER_BACK_DEG * c), mid, (int16_t)(mid + LEVER_FWD_DEG * c) };
    else if (ax == AX_PEDAL) cal.axis[ax] = { 0, 300, 300, 3800 };
    else cal.axis[ax] = { 0, (int16_t)(mid - 30 * c), mid, (int16_t)(mid + 30 * c) };
  }
}

static void saveCalibration() {
  cal.magic = CAL_MAGIC;
  cal.checksum = calChecksum(cal);
  EEPROM.put(0, cal);
  calValid = true;
}

static void loadCalibration() {
  EEPROM.get(0, cal);
  calValid = cal.magic == CAL_MAGIC && cal.checksum == calChecksum(cal);
  if (CAL_FILE_ID && (!calValid || cal.fileId != CAL_FILE_ID)) {
    // this build carries a calibration file the board hasn't taken yet: it wins over the saved one
    for (uint8_t ax = 0; ax < AX_COUNT; ax++) cal.axis[ax] = CAL_FILE[ax];
    cal.fileId = CAL_FILE_ID;
    saveCalibration();
  } else if (!calValid) {
    cal.fileId = 0;
    loadDefaultCalibration();
  }
}

// Returns a bit per axis that was not calibrated properly (0 = all good).
static uint8_t calProblems() {
  uint8_t bad = 0;
  for (uint8_t ax = 0; ax < AX_COUNT; ax++) {
    if (!axisUsed(ax)) continue;
    const AxisCal &c = cal.axis[ax];
    float toLo = c.mid - c.lo, toHi = c.hi - c.mid, k = countsPerDeg(ax);
    float shortSide = min(toLo, toHi), longSide = max(toLo, toHi);
    bool ok;
    if (isLever(ax)) {
      float ratio = longSide > 0 ? shortSide / longSide : 0, want = LEVER_BACK_DEG / LEVER_FWD_DEG;
      ok = longSide >= CAL_MIN_FRACTION * LEVER_FWD_DEG * k
        && shortSide >= CAL_MIN_FRACTION * LEVER_BACK_DEG * k
        && fabs(ratio - want) <= CAL_RATIO_TOL * want;   // fails if the lever wasn't on idle at save
      // a gate wall, if known, sits on the long (forward) side, short of the stop
      if (c.gate) ok = ok && (toHi >= toLo ? c.gate > c.mid && c.gate < c.hi : c.gate < c.mid && c.gate > c.lo);
    } else if (ax == AX_PEDAL) {
      ok = longSide >= PEDAL_MIN_COUNTS;
    } else {
      ok = shortSide >= TWIST_MIN_DEG * k;
    }
    if (!ok) bad |= 1 << ax;
  }
  return bad;
}

// ------------------------------------------------------------- inputs -----

static void readAxes() {
  for (uint8_t i = 0; i < AX_COUNT; i++) {
    if (!axisUsed(i)) continue;
    filtered[i] += SMOOTHING * (readRaw(i) - filtered[i]);
  }
}

static void readButtonsRaw(bool *raw) {
  for (uint8_t i = 0; i < sizeof(DIRECT_PINS); i++) raw[DIRECT_BTNS[i]] = digitalRead(DIRECT_PINS[i]) == LOW;
  // PCF8574: one byte, a 0 bit = button pressed. On a bus error every console
  // button reads as released and the LED shows the fault.
  uint8_t bits = 0xFF;
  if (Wire.requestFrom(PCF_ADDR, (uint8_t)1) == 1) bits = Wire.read();
  else sensorFault = true;
  for (uint8_t i = 0; i < 8; i++) raw[PCF_ORDER[i]] = !(bits & (1 << i));
}

static void readButtons() {
  bool raw[BT_COUNT];
  readButtonsRaw(raw);
  uint32_t now = millis();
  for (uint8_t i = 0; i < BT_COUNT; i++) {
    pressEdge[i] = false;
    if (raw[i] != btnRaw[i]) {
      btnRaw[i] = raw[i];
      btnChangedAt[i] = now;
    } else if (raw[i] != btnState[i] && now - btnChangedAt[i] >= DEBOUNCE_MS) {
      btnState[i] = raw[i];
      if (!raw[i]) btnMuted[i] = false;
      if (armToggle(i)) {
        // a flip either way = one press; with VIEW held it only re-aligns
        if (btnState[BT_VIEW]) viewUsedAsShift = true;
        else if (mode == MODE_PLAY) { armPulseUntil = now + ARM_PULSE_MS; armPulseOut = raw[i] ? ARM_UP_OUT : ARM_DOWN_OUT; }
      } else if (i == BT_VIEW) {
        if (raw[i]) { viewDownAt = now; viewUsedAsShift = false; }
        else if (!viewUsedAsShift && now - viewDownAt < VIEW_TAP_MS) backPulseUntil = now + 80;
      } else if (raw[i]) {
        pressEdge[i] = true;
        btnShifted[i] = btnState[BT_VIEW];
        if (btnState[BT_VIEW]) viewUsedAsShift = true;
      }
    }
  }
}

// Bit n set = output n pressed.
static uint32_t buttonOutputs() {
  uint32_t out = 0;
  for (uint8_t i = 0; i < BT_COUNT; i++)
    if (btnState[i] && !btnMuted[i] && i != BT_VIEW && !armToggle(i)) out |= 1UL << (btnShifted[i] ? MAP_SHIFT : MAP_NORMAL)[i];
  if (pending(backPulseUntil)) out |= 1UL << O_BACK;
  if (pending(armPulseUntil)) out |= 1UL << armPulseOut;
  return out & ~(1UL << O_NONE);
}

static bool has(uint32_t out, Out o) { return out & (1UL << o); }

// -------------------------------------------------------------- mixing -----

// Lever angle in degrees: -LEVER_BACK_DEG (full brake) .. 0 (idle) .. LEVER_GATE_DEG (full
// thrust, at the gate wall) .. +LEVER_FWD_DEG (afterburner stop). The forward side is the one
// the calibrated gate is on; without a gate, the longer side (the brake zone is the shorter
// one), so pot orientation does not matter. Without a gate the wall is assumed at
// LEVER_GATE_DEG / LEVER_FWD_DEG of the forward travel.
static bool leverFwdHi(const AxisCal &c) { return c.gate ? c.gate > c.mid : c.hi - c.mid > c.mid - c.lo; }

static float leverDeg(float raw, const AxisCal &c) {
  bool hiFwd = leverFwdHi(c);
  float d = hiFwd ? raw - c.mid : c.mid - raw;                  // + = forward
  float fwdEnd = (hiFwd ? c.hi - c.mid : c.mid - c.lo) * (1.0f - CAL_END_MARGIN);
  float backEnd = (hiFwd ? c.mid - c.lo : c.hi - c.mid) * (1.0f - CAL_END_MARGIN);
  if (d < 0) return backEnd > 0 ? -clampf(-d / backEnd, 0, 1) * LEVER_BACK_DEG : 0;
  // 100 % thrust a little before the wall (CAL_END_MARGIN), so leaning on it always gets there
  // a gate past the front stop (front/gate steps swapped at calibration) would jump 40 -> 50 deg: ignore it
  float gw = c.gate ? (hiFwd ? c.gate - c.mid : c.mid - c.gate) * (1.0f - CAL_END_MARGIN) : 0;
  float g = gw > 0 && gw < fwdEnd ? gw : fwdEnd * LEVER_GATE_DEG / LEVER_FWD_DEG;
  if (d <= g) return g > 0 ? d / g * LEVER_GATE_DEG : 0;
  float rest = fwdEnd - g;
  return LEVER_GATE_DEG + (rest > 0 ? clampf((d - g) / rest, 0, 1) : 1) * (LEVER_FWD_DEG - LEVER_GATE_DEG);
}

// Twist grip: -1 .. +1 around its rest position.
static float twistNorm(float raw, const AxisCal &c) {
  float v;
  if (raw >= c.mid) v = c.hi > c.mid ? (raw - c.mid) / (c.hi - c.mid) : 0;
  else              v = c.mid > c.lo ? (raw - c.mid) / (c.mid - c.lo) : 0;
  return clampf(v / (1.0f - CAL_END_MARGIN), -1, 1);
}

// Pedal: 0 released .. 1 pressed. The pressed side is the longer one.
static float pedalNorm(float raw, const AxisCal &c) {
  float toLo = c.mid - c.lo, toHi = c.hi - c.mid;
  float v = toHi >= toLo ? (toHi > 0 ? (raw - c.mid) / toHi : 0) : (toLo > 0 ? (c.mid - raw) / toLo : 0);
  return deadzone(clampf(v / (1.0f - CAL_END_MARGIN), 0, 1), PEDAL_DEADZONE);
}

static float idleDeadzone(float deg) {
  float m = fabs(deg) - LEVER_IDLE_DEADZONE_DEG;
  return m <= 0 ? 0 : (deg > 0 ? m : -m);
}

static PadState mixPodracer(bool hold) {
  PadState s;
  static bool held = false;
  static float heldThrust = 0, heldBrake = 0;
  float twl = TWIST_L_ENABLED ? twistNorm(filtered[AX_TWIST_L], cal.axis[AX_TWIST_L]) : 0;
  float twr = TWIST_R_ENABLED ? twistNorm(filtered[AX_TWIST_R], cal.axis[AX_TWIST_R]) : 0;

  float a[2];
  for (uint8_t i = 0; i < 2; i++) {
    a[i] = leverDeg(filtered[i], cal.axis[i]);
    // the grip's twist pushes on its lever: take it back out, but only off the
    // idle click (on the click the lever can't move, so there's nothing to undo)
    if (fabs(a[i]) > LEVER_IDLE_DEADZONE_DEG) a[i] -= (i == 0 ? TWIST_TO_LEVER_DEG_L * twl : TWIST_TO_LEVER_DEG_R * twr);
    s.lever[i] = a[i];
    a[i] = idleDeadzone(a[i]);
  }
  // afterburner: on AB_ON_DEG past the gate, off under AB_OFF_DEG (hysteresis)
  static bool through[2] = { false, false };
  for (uint8_t i = 0; i < 2 && !hold; i++) {   // pitch hold: the afterburner keeps its state
    float past = s.lever[i] - LEVER_GATE_DEG;
    if (past > AB_ON_DEG) through[i] = true;
    else if (past < AB_OFF_DEG) through[i] = false;
  }
  bool abNow = AB_NEED_BOTH ? (through[0] && through[1]) : (through[0] || through[1]);
  static bool abWas = false;
  static uint32_t tapUntil = 0;
  static bool abToggled = false;
  static bool abLatched = false;
  if (hold) abNow = abWas;
  if (abNow && !abWas) { tapUntil = millis() + 100; abToggled = !abToggled; abLatched = true; }
  abWas = abNow;
  if (!hold && s.lever[0] <= -AB_CANCEL_DEG && s.lever[1] <= -AB_CANCEL_DEG) abLatched = false;   // both pulled back
  if (!hold && AB_MODE == AB_MODE_ZONE && !through[0] && !through[1]) abLatched = false;          // both back under the gate
  s.ab = AB_MODE == AB_MODE_HOLD ? abNow : AB_MODE == AB_MODE_TOGGLE ? abToggled
       : (AB_MODE == AB_MODE_LATCH || AB_MODE == AB_MODE_ZONE) ? abLatched : pending(tapUntil);

  // past the gate: full thrust. Yaw keeps the whole travel, so the levers still steer in
  // the afterburner zone (both on the front stop, ease one back = turn)
  const float gate = LEVER_GATE_DEG - LEVER_IDLE_DEADZONE_DEG;
  const float fwd = gate, back = LEVER_BACK_DEG - LEVER_IDLE_DEADZONE_DEG;
  float t[2], n[2];
  for (uint8_t i = 0; i < 2; i++) {
    t[i] = clampf(a[i] / fwd, 0, 1);
    n[i] = t[i] - clampf(-a[i] / back, 0, 1);   // -1 full brake .. +1 full thrust
  }

  s.thrust = THRUST_MODE == THRUST_MODE_MAX ? max(t[0], t[1]) : (t[0] + t[1]) * 0.5f;
  s.brake  = LEVER_BRAKE_ENABLED ? clampf(-(n[0] + n[1]) * 0.5f, 0, 1) : 0;
  if (PEDAL_ENABLED) s.brake = max(s.brake, pedalNorm(filtered[AX_PEDAL], cal.axis[AX_PEDAL]));
  // pitch hold: keep the engines where they were, remember where the levers were
  if (hold && !held) { heldThrust = s.thrust; heldBrake = s.brake; }
  held = hold;
  if (held) { s.thrust = heldThrust; s.brake = heldBrake; }

  // same scale on both sides of idle: 5 deg apart steers the same in thrust or brake
  float yaw = deadzone(clampf((a[0] - a[1]) / fwd * YAW_GAIN, -1, 1), YAW_DEADZONE);
  yaw = expo(yaw, YAW_EXPO);
  if (yaw != 0) yaw = yaw > 0 ? YAW_MIN_OUT + (1 - YAW_MIN_OUT) * yaw : -YAW_MIN_OUT + (1 - YAW_MIN_OUT) * yaw;
  // low-pass in time (YAW_SMOOTH_MS): the hands never hold two levers perfectly still
  static float yawF = 0;
  static uint32_t lastUs = 0;
  uint32_t nowUs = micros();
  float dtMs = lastUs ? (nowUs - lastUs) / 1000.0f : 0;
  lastUs = nowUs;
  yawF = YAW_SMOOTH_MS > 0 ? yawF + (yaw - yawF) * (1.0f - expf(-dtMs / YAW_SMOOTH_MS)) : yaw;
  s.yaw = yawF;

  // the grip twisted furthest wins
  float tw = fabs(twl) >= fabs(twr) ? twl : twr;
  float pitch = deadzone(tw, PITCH_DEADZONE);
  if (INVERT_PITCH) pitch = -pitch;
  if (held) {
    // lever position = pitch: front stop +1 (stick forward, nose down), idle 0, back stop -1.
    // The lever furthest from idle wins.
    float p[2];
    for (uint8_t i = 0; i < 2; i++)
      p[i] = clampf(s.lever[i] >= 0 ? s.lever[i] / LEVER_FWD_DEG : s.lever[i] / LEVER_BACK_DEG, -1, 1);
    float lp = deadzone(fabs(p[0]) >= fabs(p[1]) ? p[0] : p[1], PITCH_DEADZONE);
    if (fabs(lp) > fabs(pitch)) pitch = lp;
  }
  s.pitch = expo(pitch, PITCH_EXPO);
  return s;
}

// -------------------------------------------------------------- output -----

#if defined(USB_XINPUT)
static void sendPad(const PadState &s, uint32_t out, bool neutral) {
  if (neutral) {
    XInput.releaseAll();
    XInput.send();
    return;
  }
  XInput.setTrigger(TRIGGER_RIGHT, (int32_t)(s.thrust * 255));
  XInput.setTrigger(TRIGGER_LEFT,  (int32_t)(s.brake * 255));
  XInput.setJoystick(JOY_LEFT, (int32_t)(s.yaw * 32767), (int32_t)(s.pitch * 32767));
  XInput.setJoystick(JOY_RIGHT,
    (has(out, O_RS_RIGHT) ? 32767 : 0) - (has(out, O_RS_LEFT) ? 32767 : 0),
    (has(out, O_RS_UP) ? 32767 : 0) - (has(out, O_RS_DOWN) ? 32767 : 0));

  XInput.setButton(BUTTON_A,     has(out, O_A));
  XInput.setButton(BUTTON_B,     has(out, O_B));
  XInput.setButton(BUTTON_X,     has(out, O_X));
  XInput.setButton(BUTTON_Y,     has(out, O_Y));
  XInput.setButton(BUTTON_LB,    has(out, O_LB));
  XInput.setButton(BUTTON_RB,    has(out, O_RB));
  XInput.setButton(BUTTON_BACK,  has(out, O_BACK));
  XInput.setButton(BUTTON_START, has(out, O_START));
  XInput.setButton(BUTTON_L3,    has(out, O_L3));
  XInput.setButton(BUTTON_R3,    has(out, O_R3));
  XInput.setDpad(has(out, O_UP), has(out, O_DOWN), has(out, O_LEFT), has(out, O_RIGHT));
  XInput.send();
}

static bool usbAwake() { return XInput.connected() && !(_usbSuspendState & (1 << SUSPI)); }

#else
// HID gamepad: 14 buttons (Xbox order, then right-stick directions as
// buttons 11-14), a hat, and six separate axes:
//   X yaw, Y pitch (forward = up), Z thrust, Rz brake, Rx/Ry raw left/right lever
const uint8_t HID_REPORT_ID = 3;
static const uint8_t hidDescriptor[] PROGMEM = {
  0x05, 0x01, 0x09, 0x05, 0xA1, 0x01, 0x85, HID_REPORT_ID,
  0x05, 0x09, 0x19, 0x01, 0x29, 0x10, 0x15, 0x00, 0x25, 0x01, 0x75, 0x01, 0x95, 0x10, 0x81, 0x02,  // 16 buttons
  0x05, 0x01, 0x09, 0x39, 0x15, 0x00, 0x25, 0x07, 0x35, 0x00, 0x46, 0x3B, 0x01, 0x65, 0x14,
  0x75, 0x04, 0x95, 0x01, 0x81, 0x42,                                                              // hat
  0x65, 0x00, 0x75, 0x04, 0x95, 0x01, 0x81, 0x03,                                                  // padding
  0x09, 0x30, 0x09, 0x31, 0x09, 0x32, 0x09, 0x35, 0x09, 0x33, 0x09, 0x34,
  0x16, 0x01, 0x80, 0x26, 0xFF, 0x7F, 0x75, 0x10, 0x95, 0x06, 0x81, 0x02,                          // 6 axes
  0xC0
};

struct __attribute__((packed)) HidReport {
  uint16_t buttons;
  uint8_t hat;
  int16_t axis[6];
};
HidReport lastReport;

static int16_t hidAxis(float v) { return (int16_t)(clampf(v, -1, 1) * 32767); }

static void sendHid(const PadState &s, uint32_t out, bool neutral) {
  HidReport r;
  memset(&r, 0, sizeof(r));
  const Out order[14] = { O_A, O_B, O_X, O_Y, O_LB, O_RB, O_BACK, O_START, O_L3, O_R3,
                          O_RS_UP, O_RS_DOWN, O_RS_LEFT, O_RS_RIGHT };
  r.hat = 8;  // centred
  if (!neutral) {
    for (uint8_t i = 0; i < 14; i++) if (has(out, order[i])) r.buttons |= 1 << i;
    int8_t x = has(out, O_RIGHT) - has(out, O_LEFT), y = has(out, O_DOWN) - has(out, O_UP);
    static const uint8_t hats[3][3] = { { 7, 0, 1 }, { 6, 8, 2 }, { 5, 4, 3 } };  // [y][x]
    r.hat = hats[y + 1][x + 1];
    r.axis[0] = hidAxis(s.yaw);
    r.axis[1] = hidAxis(-s.pitch);
    r.axis[2] = hidAxis(s.thrust * 2 - 1);
    r.axis[3] = hidAxis(s.brake * 2 - 1);
    r.axis[4] = hidAxis(s.lever[0] >= 0 ? s.lever[0] / LEVER_FWD_DEG : s.lever[0] / LEVER_BACK_DEG);
    r.axis[5] = hidAxis(s.lever[1] >= 0 ? s.lever[1] / LEVER_FWD_DEG : s.lever[1] / LEVER_BACK_DEG);
  } else {
    r.axis[2] = r.axis[3] = -32767;
  }
  if (memcmp(&r, &lastReport, sizeof(r)) == 0) return;
  lastReport = r;
  HID().SendReport(HID_REPORT_ID, &r, sizeof(r));
}

static void sendPad(const PadState &s, uint32_t out, bool neutral) {
  sendHid(s, out, neutral);

  static uint32_t last = 0;
  if (millis() - last < SERIAL_PRINT_MS) return;
  last = millis();
  Serial.print(neutral ? F("[CAL] ") : F(""));
  if (sensorFault) Serial.print(F("[SENSOR FAULT] "));
  Serial.print(F("raw L/R/tL/tR/ped "));
  for (uint8_t i = 0; i < AX_COUNT; i++) { Serial.print((int)filtered[i]); Serial.print(' '); }
  Serial.print(F("| deg ")); Serial.print(s.lever[0], 1); Serial.print(' '); Serial.print(s.lever[1], 1);
  Serial.print(F(" | thrust ")); Serial.print(s.thrust, 2);
  Serial.print(F(" brake "));   Serial.print(s.brake, 2);
  Serial.print(F(" yaw "));     Serial.print(s.yaw, 2);
  Serial.print(F(" pitch "));   Serial.print(s.pitch, 2);
  if (s.ab) Serial.print(F(" AFTERBURNER"));
  Serial.print(F(" | btn "));
  for (uint8_t i = 0; i < BT_COUNT; i++) Serial.print(btnState[i] ? '1' : '0');
  Serial.print(F(" out 0x")); Serial.println(out, HEX);
}

static bool usbAwake() { return !(_usbSuspendState & (1 << SUSPI)); }
#endif

// ------------------------------------------------------------ haptics -----

// Pins 9/10 = OC1A/OC1B. Timer1 phase-correct 8-bit, no prescaler: 31.4 kHz,
// above hearing, so the motors don't whine.
static void hapticsBegin() {
  pinMode(PIN_HAPTIC_L, OUTPUT);
  pinMode(PIN_HAPTIC_R, OUTPUT);
  TCCR1A = _BV(COM1A1) | _BV(COM1B1) | _BV(WGM10);
  TCCR1B = _BV(CS10);
  OCR1A = OCR1B = 0;
}

// Feedback buzzes (calibration): count pulses of 120 ms on both grips.
uint8_t buzzLeft = 0;
uint32_t buzzAt = 0;
static void buzz(uint8_t count) { buzzLeft = count * 2; buzzAt = millis(); }

// 0 stays off; anything else is scaled into [HAPTIC_MIN, HAPTIC_MAX] so the motor always starts
static uint8_t hapticPwm(uint8_t level) {
  if (level == 0 || HAPTIC_MAX == 0) return 0;
  return HAPTIC_MIN + (uint16_t)(HAPTIC_MAX - HAPTIC_MIN) * level / 255;
}

// Debug build: the bench app's motor test ('h' serial command) runs both motors for HAPTIC_TEST_MS.
const uint16_t HAPTIC_TEST_MS = 800;
uint8_t hapticTestL = 0, hapticTestR = 0;
uint32_t hapticTestUntil = 0;

static void updateRumble() {
  uint8_t l = 0, r = 0;
#if defined(USB_XINPUT)
  l = XInput.getRumbleLeft();    // heavy rumble -> left grip
  r = XInput.getRumbleRight();   // light rumble -> right grip
  static uint8_t lastL = 0, lastR = 0;
  static uint32_t sameSince = 0;
  if (l != lastL || r != lastR) { lastL = l; lastR = r; sameSince = millis(); }
  if (RUMBLE_STUCK_MS && (l || r) && millis() - sameSince > RUMBLE_STUCK_MS) l = r = 0;
#else
  if (hapticTestUntil && (int32_t)(millis() - hapticTestUntil) < 0) { l = hapticTestL; r = hapticTestR; }
  else hapticTestUntil = 0;
#endif
  if (!usbAwake()) l = r = 0;
  if (buzzLeft) {
    if (millis() - buzzAt >= 120) { buzzLeft--; buzzAt = millis(); }
    l = r = (buzzLeft & 1) ? 255 : 0;
  }
  OCR1A = hapticPwm(l);
  OCR1B = hapticPwm(r);
}

// --------------------------------------------------------- calibration -----

uint32_t comboSince = 0, calStartedAt = 0, calErrorUntil = 0;

static void beginCalibration() {
  mode = MODE_CALIBRATE;
  calStartedAt = millis();
  calBackup = cal;
  for (uint8_t i = 0; i < AX_COUNT; i++) {
#if LEVER_SENSOR == SENSOR_AS5600
    if (isLever(i)) { cal.axis[i].zero = sampleAxis(i); cal.axis[i].gate = 0; resetFilter(i); }
#endif
    int16_t v = (int16_t)filtered[i];
    cal.axis[i].lo = cal.axis[i].mid = cal.axis[i].hi = v;
  }
  buzz(1);
}

static void endCalibration(bool keep) {
  if (!keep) {
    cal = calBackup;
    for (uint8_t i = 0; i < AX_COUNT; i++) if (axisUsed(i)) resetFilter(i);
  }
  mode = MODE_PLAY;
  comboSince = 0;
  // the START / CIRCLE that ended it is still down: don't let it reach the game
  for (uint8_t i = 0; i < BT_COUNT; i++) btnMuted[i] = btnState[i] && !armToggle(i);
}

static void runCalibration() {
  for (uint8_t i = 0; i < AX_COUNT; i++) {
    int16_t v = (int16_t)filtered[i];
    if (v < cal.axis[i].lo) cal.axis[i].lo = v;
    if (v > cal.axis[i].hi) cal.axis[i].hi = v;
  }
  if (pressEdge[BT_CIRCLE] || millis() - calStartedAt > CAL_TIMEOUT_MS) {
    endCalibration(false);
    buzz(2);
  } else if (pressEdge[BT_START]) {
    // Levers on the idle detent and grips released: this is "center".
    for (uint8_t i = 0; i < AX_COUNT; i++) cal.axis[i].mid = (int16_t)filtered[i];
    // the gate walls are kept from the file / last calibration, unless they no longer fit
    for (uint8_t i = 0; i <= AX_LEVER_R; i++) {
      AxisCal &c = cal.axis[i];
      bool hiLong = c.hi - c.mid >= c.mid - c.lo;
      if (c.gate && !(hiLong ? c.gate > c.mid && c.gate < c.hi : c.gate < c.mid && c.gate > c.lo)) c.gate = 0;
    }
    uint8_t bad = calProblems();
    if (bad) {
      // keep calibrating: move the axis that was missed, then press START again
      calErrorUntil = millis() + 1500;
      buzz(3);
#if !defined(USB_XINPUT)
      Serial.print(F("[CAL] not saved, check axes (bit 0 = left lever ... 4 = pedal): 0b"));
      Serial.println(bad, BIN);
#endif
    } else {
      saveCalibration();
      endCalibration(true);
      buzz(1);
    }
  }
}

static void checkCalibrationCombo() {
  // START must have gone down while VIEW was held, so it never reached the game
  if (btnState[BT_VIEW] && btnState[BT_START] && btnShifted[BT_START]) {
    if (comboSince == 0) comboSince = millis();
    else if (millis() - comboSince >= CAL_HOLD_MS) beginCalibration();
  } else {
    comboSince = 0;
  }
}

// ------------------------------------------------------- pre-flight check ---
uint32_t preflightUntil = 0;
static void checkPreflight(const PadState &s) {
  static const uint8_t seq[4] = { BT_UP, BT_RIGHT, BT_DOWN, BT_LEFT };
  static uint8_t step = 0;
  static uint32_t lastAt = 0;
  if (!PREFLIGHT_ENABLED) return;
  uint32_t now = millis();
  if (step && now - lastAt > PREFLIGHT_GAP_MS) step = 0;
  for (uint8_t k = 0; k < 4; k++) {
    if (!pressEdge[seq[k]]) continue;
    if (seq[k] == seq[step]) { step++; lastAt = now; }
    else step = seq[k] == seq[0] ? 1 : 0, lastAt = now;
  }
  if (step == 4) {
    step = 0;
    if (s.thrust > 0 || s.brake > 0) return;          // levers must be at idle
    preflightUntil = now + 1200;                       // LED: three blinks
    buzz(sensorFault || !calValid ? 3 : 1);
  }
}

bool abLed = false;
// LED brightness: the LED pin has no hardware PWM, so Timer3 (free: Timer0 = millis, Timer1 =
// haptics) ticks at 16 kHz and switches it on for ledDuty of every 64 ticks (250 Hz, no flicker).
// The brightness (0..100 %) is kept in EEPROM after the calibration; the bench app sets it over
// serial ('b' + percent + newline) on the debug build, and the XInput build keeps what was saved.
const int SETTINGS_ADDR = 100;          // after Calibration (56 bytes)
const uint16_t SETTINGS_MAGIC = 0x5053;
struct Settings { uint16_t magic; uint8_t ledPct; };
Settings settings;
volatile uint8_t ledDuty = 64;          // of 64
volatile bool ledWant = false;
volatile uint8_t *ledPort;
uint8_t ledMask;

ISR(TIMER3_COMPA_vect) {
  static uint8_t phase = 0;
  phase = (phase + 1) & 63;
  if (ledWant && phase < ledDuty) *ledPort |= ledMask; else *ledPort &= ~ledMask;
}

// Perceived brightness is roughly quadratic in duty: 50 % -> 16/64. Anything above 0 stays visible.
static void setLedBrightness(uint8_t pct) {
  if (pct > 100) pct = 100;
  settings.ledPct = pct;
  uint16_t d = ((uint16_t)pct * pct * 64 + 5000) / 10000;
  ledDuty = pct && !d ? 1 : d;
}

static void ledBegin() {
  pinMode(PIN_LED, OUTPUT);
  ledPort = portOutputRegister(digitalPinToPort(PIN_LED));
  ledMask = digitalPinToBitMask(PIN_LED);
  EEPROM.get(SETTINGS_ADDR, settings);
  setLedBrightness(settings.magic == SETTINGS_MAGIC ? settings.ledPct : LED_BRIGHTNESS);
  noInterrupts();
  TCCR3A = 0;
  TCCR3B = _BV(WGM32) | _BV(CS31);      // CTC, clk/8 = 2 MHz
  OCR3A = 124;                          // 2 MHz / 125 = 16 kHz
  TIMSK3 = _BV(OCIE3A);
  interrupts();
}

static void saveSettings() {
  settings.magic = SETTINGS_MAGIC;
  EEPROM.put(SETTINGS_ADDR, settings);  // only writes the bytes that changed
}

// In play: on = armed. Armed with the afterburner lit: fast blink. A thumb button held: slow blink.
// A grip trigger click: one blink (LED_TRIGGER_MS: off when armed, on when not), then the armed state.
// Faults and calibration come first.
uint32_t trigBlinkUntil = 0;
static void updateLed() {
  uint32_t t = millis();
  bool on;
  if (pressEdge[BT_TRIGGER_R] || pressEdge[BT_ABILITY]) trigBlinkUntil = t + LED_TRIGGER_MS;
  if (pending(preflightUntil)) on = ((preflightUntil - t) / 200) % 2;   // pre-flight: 3 blinks
  else if (pending(calErrorUntil)) on = (t / 40) % 2;   // flicker: not saved
  else if (mode == MODE_CALIBRATE) on = (t / 100) % 2;                        // fast blink: calibrating
  else if (sensorFault)            on = (t % 1000) < 400 && (t % 200) < 100;  // double blink: I2C (buttons / encoder)
  else if (!calValid)              on = (t / 1000) % 2;                       // slow blink: never calibrated
  else if (pending(trigBlinkUntil)) on = !btnState[BT_ARM];        // trigger click: one blink against the armed state
  else if (btnState[BT_ARM] && abLed) on = (t / LED_AB_HALF_MS) % 2;          // armed + afterburner: fast blink
  else if (btnState[BT_BOOST] || btnState[BT_DRIFT]) on = (t / LED_THUMB_HALF_MS) % 2;   // thumb held: slow blink
  else                             on = btnState[BT_ARM];                      // armed: steady
  ledWant = on;
}

#if !defined(USB_XINPUT)
// Debug build: 'c' on the serial port prints the calibration in use (also once at power-up), so the
// bench app can check the board took the calibration file:
//   [CALDUMP] file <CAL_FILE_ID> board <fileId> valid <0|1> | zero lo mid hi gate | ... (5 axes)
static void dumpCalibration() {
  Serial.print(F("[CALDUMP] file ")); Serial.print(CAL_FILE_ID);
  Serial.print(F(" board ")); Serial.print(cal.fileId);
  Serial.print(F(" valid ")); Serial.print(calValid ? 1 : 0);
  for (uint8_t i = 0; i < AX_COUNT; i++) {
    const AxisCal &c = cal.axis[i];
    Serial.print(F(" | ")); Serial.print(c.zero); Serial.print(' '); Serial.print(c.lo); Serial.print(' ');
    Serial.print(c.mid); Serial.print(' '); Serial.print(c.hi); Serial.print(' '); Serial.print(c.gate);
  }
  Serial.println();
  Serial.print(F("[LED] brightness ")); Serial.println(settings.ledPct);
}

// Serial commands, one per line: 'c' prints the calibration and the LED brightness;
// 'b<0..100>' sets the LED brightness (saved to EEPROM after 1 s without a new value);
// 'h<left> <right>' (0..255 each) runs the grip motors for HAPTIC_TEST_MS.
static void serialCommands() {
  static bool dumped = false;
  static char line[12];
  static uint8_t n = 0;
  static uint32_t saveAt = 0;
  if (!dumped && Serial) { dumped = true; dumpCalibration(); }
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch != '\n' && ch != '\r') { if (n < sizeof(line) - 1) line[n++] = ch; continue; }
    line[n] = 0;
    if (line[0] == 'c') dumpCalibration();
    else if (line[0] == 'b' && n > 1) {
      setLedBrightness(atoi(line + 1));
      saveAt = millis() + 1000;
      Serial.print(F("[LED] brightness ")); Serial.println(settings.ledPct);
    }
    else if (line[0] == 'h' && n > 1) {
      const char *sp = strchr(line + 1, ' ');
      hapticTestL = constrain(atoi(line + 1), 0, 255);
      hapticTestR = sp ? constrain(atoi(sp + 1), 0, 255) : 0;
      hapticTestUntil = millis() + HAPTIC_TEST_MS;
      Serial.print(F("[HAPTIC] ")); Serial.print(hapticTestL); Serial.print(' '); Serial.println(hapticTestR);
    }
    n = 0;
  }
  if (saveAt && (int32_t)(millis() - saveAt) >= 0) { saveAt = 0; saveSettings(); }
}
#endif

// --------------------------------------------------------------- main ------

void setup() {
  for (uint8_t i = 0; i < sizeof(DIRECT_PINS); i++) pinMode(DIRECT_PINS[i], INPUT_PULLUP);
  ledBegin();
  hapticsBegin();

  // ADC clock 250 kHz (prescaler 64): 4x oversampling of 5 axes stays near 1 ms
  ADCSRA = (ADCSRA & ~0x07) | _BV(ADPS2) | _BV(ADPS1);

  // 100 kHz: the PCF8574's limit (the AS5600 would take 1 MHz)
  Wire.begin();
  Wire.setClock(100000);
  Wire.setWireTimeout(2000, true);
  Wire.beginTransmission(PCF_ADDR);   // all PCF8574 pins high = inputs with pull-up
  Wire.write(0xFF);
  Wire.endTransmission();

  loadCalibration();
  for (uint8_t i = 0; i < AX_COUNT; i++) if (axisUsed(i)) resetFilter(i);

  // the ARM switch's position at power-on is its state, not a flip
  if (ARM_IS_TOGGLE) {
    bool raw[BT_COUNT];
    readButtonsRaw(raw);
    btnRaw[BT_ARM] = btnState[BT_ARM] = raw[BT_ARM];
    sensorFault = false;
  }

#if defined(USB_XINPUT)
  XInput.setAutoSend(false);
  XInput.begin();
#else
  static HIDSubDescriptor node(hidDescriptor, sizeof(hidDescriptor));
  HID().AppendDescriptor(&node);
  Serial.begin(115200);
#endif
}

void loop() {
  sensorFault = false;
  readAxes();
  readButtons();

  // pitch hold: both thumb buttons down. Once in it, both are muted until released, so
  // letting go of one never fires the other's air brake / drift.
  bool pitchHold = PITCH_HOLD_ENABLED && mode == MODE_PLAY && btnState[BT_BOOST] && btnState[BT_DRIFT]
                   && !(btnMuted[BT_BOOST] && btnMuted[BT_DRIFT] && !pitchHoldOn);
  if (pitchHold) btnMuted[BT_BOOST] = btnMuted[BT_DRIFT] = true;
  pitchHoldOn = pitchHold;
  // a lone thumb press waits PITCH_HOLD_CHORD_MS for the other one before acting
  bool thumbWait[2] = { false, false };
  if (PITCH_HOLD_ENABLED) {
    const uint8_t th[2] = { BT_BOOST, BT_DRIFT };
    for (uint8_t i = 0; i < 2; i++)
      thumbWait[i] = btnState[th[i]] && millis() - btnChangedAt[th[i]] < PITCH_HOLD_CHORD_MS;
  }

  PadState s = mixPodracer(pitchHold);
  if (btnState[BT_BOOST] && !btnMuted[BT_BOOST] && !thumbWait[0]) s.brake = max(s.brake, AIRBRAKE_LEVEL);   // right thumb: air brake
  uint32_t out = buttonOutputs();
  if (thumbWait[1]) out &= ~(1UL << (btnShifted[BT_DRIFT] ? MAP_SHIFT : MAP_NORMAL)[BT_DRIFT]);
  if (s.ab) out |= 1UL << AB_OUT;
  abLed = s.ab;
  if (mode == MODE_PLAY) {
    checkCalibrationCombo();
    checkPreflight(s);
    sendPad(s, out, false);
  } else {
    runCalibration();
    sendPad(s, out, true);  // neutral pad while calibrating
  }

  updateRumble();
  updateLed();
#if !defined(USB_XINPUT)
  serialCommands();
#endif
}
