// PodWheel - shared types (kept in a header so the Arduino prototype
// generator sees them before the functions that use them)
#pragma once
#include <Arduino.h>

enum AxisId : uint8_t { AX_LEVER_L, AX_LEVER_R, AX_TWIST_L, AX_TWIST_R, AX_PEDAL, AX_COUNT };

// All raw values use one 12-bit scale (0..4095): a pot is read 4 times and
// summed, an AS5600 is 12-bit natively.
struct AxisCal {
  int16_t zero; // AS5600 only: raw angle that maps to 2048, so travel never wraps
  int16_t lo;   // raw value at one end of travel
  int16_t mid;  // raw value at idle detent / grip at rest / pedal released
  int16_t hi;   // raw value at the other end
  int16_t gate; // levers: raw value resting against the afterburner gate wall (0 = unknown)
};

struct Calibration {
  uint16_t magic;
  uint16_t fileId;   // CAL_FILE_ID of the calibration file these values came from (0 = none)
  AxisCal axis[AX_COUNT];
  uint16_t checksum;
};

struct PadState {
  float thrust;  // 0..1  R2
  float brake;   // 0..1  L2
  float yaw;     // -1..1 L-stick X (+ = right)
  float pitch;   // -1..1 L-stick Y (+ = stick pushed forward)
  float lever[2];// lever angles in degrees (-back .. +fwd), for the debug output
  bool  ab;      // afterburner button down
};

// Physical buttons
enum ButtonId : uint8_t {
  BT_BOOST, BT_DRIFT, BT_ABILITY, BT_TRIGGER_R, BT_AUX,           // direct pins
  BT_UP, BT_DOWN, BT_LEFT, BT_RIGHT, BT_ARM, BT_START, BT_CIRCLE, // console, via the PCF8574
  BT_VIEW,                                                        // console; also the SHIFT key
  BT_COUNT
};

// What a button sends to the PC (Xbox names; PlayStation names in config.h)
enum Out : uint8_t {
  O_NONE, O_A, O_B, O_X, O_Y, O_LB, O_RB, O_BACK, O_START, O_L3, O_R3,
  O_UP, O_DOWN, O_LEFT, O_RIGHT,
  O_RS_UP, O_RS_DOWN, O_RS_LEFT, O_RS_RIGHT,   // right stick pushed fully (camera / look back)
  O_COUNT
};
