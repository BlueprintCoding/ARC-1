# ARC-1

**An open-source, 3D-printable twin-throttle racing controller.**
Two real levers, one per engine: push both forward to go flat out, ease one
back to turn toward that side. To the PC it is a standard Xbox 360
controller, so the game needs no mods and the PC needs no bridge software.

Designed and tuned for *Star Wars: Galactic Racer*. It works with any game
that takes an Xbox controller.

![ARC-1](docs/img/hero.jpg)

▶ **See it race:** [first tests on X](https://x.com/BensegY/status/2116945229139894321)

📖 **[Interactive build guide](https://benybens.github.io/ARC-1/docs/guide/)** ·
**[Parts viewer](https://benybens.github.io/ARC-1/docs/parts/)** ·
**[Download v0.7](https://github.com/benybens/ARC-1/releases/latest)** (STLs + ready-to-print Bambu A1 plates)

🔔 **[Follow the project](#follow-the-project):** ARC-R, the assembled version ·
live builds on Twitch · videos on TikTok and YouTube

> **Status: working prototype.** Both levers, both grips and the console are
> built and race in Galactic Racer. The v0.6 outer shell is designed and
> checked in CAD but not printed yet. Expect to adjust tolerances for your
> printer. Issues and photos of your build are welcome.

## How it flies

- **Throttle** = the lever pushed furthest. Both forward: full speed.
- **Steering** = the *difference* between the two levers, as on a real pod.
  Ease the left lever back and you turn left. Same feel in thrust and in brake.
- **Afterburner gate**: at full thrust each lever meets a spring-loaded wall.
  Push both through it and the afterburner lights. It stays on while at least
  one lever is past the gate, so you can ease one back to corner; bring both
  back under the gate to cut it.
- **Twist grips** for pitch, spring-centred.
- **Thumbs and fingers**: boost/air brake, drift, ability and the ramjet are on
  the grips, so you never let go of the levers mid-race. The centre console
  holds the menu buttons and a guarded ARM toggle switch.

### The deadzone trick

Galactic Racer applies a fixed stick deadzone of about **0.22** that can't be
changed in game, so small steering inputs do nothing. ARC-1's firmware maps the
smallest steering difference to just past 0.22 (`YAW_MIN_OUT`, with a tiny
`YAW_DEADZONE` of 0.01 so the output doesn't flip around centre). Small
corrections finally steer the pod. Useful for any stick-to-pad setup.

## Features

- **XInput** (Xbox 360) firmware: no driver, Steam Input works. A second build
  is a **DirectInput** gamepad with every axis separate, for sims.
- **Calibration from the controller itself**, checked before it's saved and
  stored in EEPROM, or guided from the bench app (`tools/benchview`).
- **Idle click** on each lever; behind it is brake, in front of it thrust.
  **Friction mode** optional: thrust stays where you leave it.
- **Hard stops on steel pins into a 10 mm wall**, never through the pivot
  thread, so idle doesn't drift.
- **Desk-mount ears** on both pods (M6 bolt, wood screw or C-clamp).
- **Haptics** in both handles (optional), at 31 kHz PWM so the motors don't whine.
- **Optional AS5600 magnetic encoders** for the levers and an optional brake pedal.
- **Ordinary parts**: Arduino Pro Micro, 10 k pots, a PCF8574 module,
  skateboard bearings, 16 mm push buttons, M3–M8 screws.
- **Parametric CAD** in OpenSCAD: lever travel, arm shape, grip size and button
  layout in one file (`cad/params.scad`). Every part fits a **220 × 220 mm** bed.

## Control mapping

| Cockpit | Game (PS5 name) |
|---|---|
| Both levers forward | R2 — thrust |
| Both levers through the gate | Cross ✕ — afterburner |
| Lever difference | L-stick X — yaw |
| Grip twisted furthest | L-stick Y — pitch |
| Right thumb | L2 — air brake (full while held) |
| Left thumb | Square □ — drift / kinetic / knife edge |
| Left trigger | L1 — ability |
| Right trigger | R3 — ramjet |
| AUX button | R1 |
| ARM toggle switch | one press per flip: up = Square, down = Cross (pre-race checks) |
| Console | D-pad, Options, Circle, Create (tap VIEW) |
| Hold VIEW + console | Triangle, L3, right stick (look back / left / right) |

Details, mixing formulas and every tunable value are in
[docs/CONTROL_MAPPING.md](docs/CONTROL_MAPPING.md) and
`firmware/PodWheel/config.h`.

## Getting started

0. **Try it first, no hardware needed.** `tools/virtual/run.bat` turns a PS5
   controller into a virtual ARC-1 (each stick is one engine lever), so you can
   feel the controls in the game before printing anything.
   See [tools/virtual/README.md](tools/virtual/README.md).
1. **Parts.** [docs/BOM.md](docs/BOM.md), or the shorter list for a first build
   in [docs/PROTOTYPE.md](docs/PROTOTYPE.md).
2. **Print.** On a Bambu Lab A1, grab the ready-to-print plates from the
   [latest release](https://github.com/benybens/ARC-1/releases/latest): 13
   plates with supports, brims, walls and infill already set per part (PETG HF,
   PLA for the covers and console lid, TPU for the grips; about 56 h and 1.8 kg).
   Other printers: the STLs are in [`stl/`](stl) and in the release ZIP. To
   regenerate them after a CAD change, install [OpenSCAD](https://openscad.org)
   and run `tools/export_stl.sh` (on Windows, from Git Bash with
   `OPENSCAD="/c/Program Files/OpenSCAD/openscad.com"`). `tools/check_stl.py`
   checks every part; `python tools/bambu_plates.py --release` rebuilds the plates.
3. **Build and wire.** [docs/BUILD_GUIDE.md](docs/BUILD_GUIDE.md), or the
   interactive version in [docs/guide/](docs/guide/index.html).
   [docs/WIRING.md](docs/WIRING.md) has every wire; [docs/parts/](docs/parts/index.html)
   names every part.
4. **Flash and calibrate.** [docs/ASSEMBLY.md § 5–6](docs/ASSEMBLY.md#5-flash-the-firmware).
   The bench app (`tools/benchview`) tests every input and runs the guided
   calibration.

What we learned building the first one: [docs/LESSONS.md](docs/LESSONS.md).

## Repository

```
cad/                 OpenSCAD sources (params.scad = all dimensions)
  body.scad          side pods (pivot + pot), console, button panel, console lid
  arm.scad           lever arm, pivot coupler, spacer, cap
  spring.scad        return-to-idle springs, crank plate, idle click
  grip.scad          grip head with buttons, twist grip, pot retainer
  shell.scad         v0.6 "arch bridge" outer shell
  skin.scad          grip dressing + the superseded v0.5 skin
  assembly.scad      full preview
stl/                 every printable part, exported from cad/
firmware/PodWheel/   Arduino firmware (config.h = everything tunable)
tools/               STL export and checks, fastener check, Bambu plates,
                     bench app (benchview), virtual controller (virtual)
docs/                BOM, wiring, build guide, control mapping, lessons
```

*PodWheel* is the project's code name: you'll still find it in file names and
the firmware folder.

## v0.6: the arch-bridge shell

![v0.6](docs/img/v06/concept_angle.png)

One outer shell around the unchanged mechanism: a raised centre bridge with the
screen and the ARM toggle, button cheeks either side, and outer nacelles that
snap on with magnets. Designed and checked in CAD (fits the bed, watertight,
≥ 1.6 mm from the lever through its whole travel), **not printed yet**.
⚠ `shell_bridge.stl`, `shell_cheek_left.stl` and `shell_cheek_right.stl` don't
pass `tools/check_stl.py` yet (floating bodies, hanging edges): fix pending.
Every part of the working prototype passes.
Build steps: [ASSEMBLY.md § 7](docs/ASSEMBLY.md#7-shell-the-podracer-look-v06-optional).

## Follow the project

ARC-1 keeps moving, and the next version is on its way.

- **ARC-R, delivered assembled.** The planned version for people who would
  rather race than print and solder. It is designed so far, not built yet, and
  has no date or price. **[Sign up at outlandsight.com/arc-r](https://outlandsight.com/arc-r?src=github)**
  to get one email when the crowdfunding campaign opens. No payment, no
  commitment.
- **Live on Twitch:** [twitch.tv/bensybns](https://www.twitch.tv/bensybns).
  Building, tuning and racing live: the best place to watch the project evolve
  and ask questions.
- **Short videos:** [TikTok @beysirtv](https://www.tiktok.com/@beysirtv) and
  [YouTube @benybensdev](https://www.youtube.com/@benybensdev).
- **News:** [@BensegY on X](https://x.com/BensegY).
- **Building one?** Open an [issue](https://github.com/benybens/ARC-1/issues)
  with your questions and photos: your feedback shapes the next version.

## Roadmap ideas

- OLED status display (the I2C pins are free).
- RP2040 port (needs the AS5600 levers: the RP2040 has only 3 ADC inputs).
- A more compact desk footprint.

## License

- **Firmware and software** (`firmware/`, `tools/`): [GNU GPL v3.0](LICENSE).
- **Hardware** (CAD sources, STLs) **and documentation** (`cad/`, `stl/`, `docs/`):
  [CC BY-NC-SA 4.0](LICENSE-HARDWARE). Build one for yourself, remix it, share
  your remix under the same terms; selling printed parts or kits needs
  permission.

*Fan project. Not affiliated with or endorsed by Lucasfilm, Disney, Fuse Games
or Secret Mode. Star Wars and Galactic Racer are trademarks of their owners.*
