# Build notes for this fork

Changes from upstream `benybens/ARC-1` for a US build: a Pro Micro, Amazon parts and
Amazon springs instead of the Tevema set.

## Firmware (`firmware/PodWheel`)

- **Left lever on A0** (`PIN_LEVER_L`). The Pro Micro has no A4 pin.
- **The author's calibration is removed.** `firmware/calibration.json` is deleted and
  `calibration.h` is regenerated with `CAL_FILE_ID = 0`. The board starts uncalibrated
  (the LED blinks slowly) until you run the calibration.
- **Both twist grips are back on** (`TWIST_L_ENABLED`, `TWIST_R_ENABLED`). Upstream turned
  them off for a broken pot.
- **`HAPTIC_MAX` is 150 instead of 200**, which keeps 3 V coin motors at about 3 V on the
  5 V supply.
- **Stuck-output fix.** The pulse and blink deadlines (BACK tap, ARM pulse, afterburner tap,
  LED blinks) are cleared once they pass. Before, after about 24.8 days powered on, they read
  as "still running" and held BACK and Square/Cross for days.
- `PCF_ADDR` stays at 0x20, which is right for a PCF8574T module such as the HW-171.

## Levers: AS5600 in analog mode

Wire each AS5600 board like a pot: VCC to 5 V, GND to GND, **DIR to GND**, OUT to the lever
pin (A0 or A1). Leave SDA and SCL unconnected. No TCA9548A multiplexer is needed. Leave
`LEVER_SENSOR` set to pot, because the analog output reads like a pot and calibration does
the rest. Print `coupler_as5600_*` and `as5600_plate_x2`, and measure your board for
`as5600_pcb` first.

## Springs (`cad/params.scad`), tuned by force

| Spring | Part | Parameter |
|---|---|---|
| Thrust | uxcell 1.0 wire × 9 OD × 35, 304 stainless | `thrust_spring` free length 35, `thrust_preload` 6 |
| Brake | uxcell 1.2 × 10 × 35, black spring steel | `brake_spring` free length 35, `brake_preload` 7 |
| Gate | uxcell 1.2 × 8 × 15, spring steel | `gate_spring = [15, 2.2]` |
| Idle click | from the assortment kit: 0.8 × 8.5 × 10, plus a 3 mm shim (or × 15) | none; set by the M4 screw |
| Twist | from the assortment kit: 0.4 × 5 × 10 | none; set with the printed shims |

The shared `spring_preload` is now split into `thrust_preload` and `brake_preload`. The
rates above are estimates. Before you print the pods:

1. **Measure each spring's rate.** Stand it on a kitchen scale and press it down a known
   distance. Rate in N/mm = grams ÷ 102 ÷ mm compressed.
2. **Set each preload** to target idle force ÷ measured rate. The targets are thrust
   11.5 N, brake 35.6 N and gate 31 N.
3. **Check for bottoming out.** Free length − preload − travel must be at least the
   spring's solid (fully closed) length + 1 mm. Travel is 15.3 mm for thrust, 5.2 mm for
   brake and 2.5 mm for the gate.

## CAD

- **Grip pot hub:** the M3 × 3 grub screw now goes through a **short M3 heat-set insert**
  (`m3_insert_l` 4.0 for M3 × 4 inserts; set `m3_insert_d` to the hole size the insert maker gives) instead of threading into the PETG. Upstream's
  LESSONS 3b and 5v rule this out for clamping screws.
- **Coin motors:** `coin_h` is 2.0 for 10 × 2 mm motors.

## Checked

The STLs in `stl/` were re-exported with OpenSCAD 2021.01 after these changes.

- `tools/check_stl.py`: 54/57 pass. The 3 that fail are the optional v0.6 shell parts
  (`shell_bridge`, `shell_cheek_left`, `shell_cheek_right`), which upstream already lists
  as failing.
- `tools/fastener_check.py`: no problems. The M5 preload nut positions in its table
  follow the shorter spring tubes (thrust 9.0, brake 18.0).
- **Thrust preload stop:** `preload_stop_x2` resized itself to 8.6 mm, from 10.1. It lets
  the screw go `preload_extra_max` (1.5 mm) past the design preload. If your thrust
  spring's solid length is more than about 12 mm, lower `preload_extra_max`, or the spring
  goes solid before the lever reaches its 50° stop.

## Measured springs (2026-12-12)

| Spring | Free | Coils | Rate | Set-up |
|---|---|---|---|---|
| Thrust, uxcell 1.0 × 9 × 35 | 35.5 | 9 | 2.07 N/mm | Print `spring_seat_thrust_x2` (2 mm) for the back tubes: 5.5 mm preload, 11.4 N idle, 43 N full. Screw to touching the seat. |
| Brake, uxcell 1.2 × 10 × 35 | 34.75 | 10 | 3.41 N/mm | Standard seat. Turn the M5 × 35 about 4.5 turns past touching the seat: 10.4 mm preload, 35.5 N idle, 53 N full. |
| Gate, uxcell 1.2 × 8 × 15 | 16 | 6 | 8.15 N/mm | Print `spring_seat_gate_x2` (3.6 mm) for the gate inserts: 3.8 mm preload, 31 N idle, 51 N at the stop. M4 × 12 fully in. |

The pod geometry is unchanged: `thrust_preload` / `brake_preload` now describe the tube, and the thin
seats / extra brake screw turns set the real preload. Standard `spring_seat_x8`: 4 needed (brake + idle click). The printed `preload_stop` is still right.
