# ARC-1 virtual controller

Try the ARC-1 in a real game **before you build one**. This tool creates a
virtual Xbox 360 controller and drives it with exactly the same podracer
mixing as the firmware. Gains, deadzones and curves are read from
`firmware/PodWheel/config.h`, and lever travel from `cad/params.scad`. If you
tune those files, the virtual controller follows.

![screenshot](screenshot.png)

## Start

Double-click **`run.bat`**. The first run sets up its own Python environment.

You need:
- **Python 3.10+** (Windows)
- **ViGEmBus**, the virtual gamepad driver. If you use DS4Windows or similar
  you already have it. Otherwise install it from
  <https://github.com/nefarius/ViGEmBus/releases>.

Check that it works: press Win+R, run `joy.cpl`, and you should see an
"Xbox 360 Controller" moving as you move the levers.

### Use the physical ARC-1 without reflashing

Keep the debug firmware on the Arduino, close Benchview (only one program can
own the COM port), then run:

```
run.bat --serial COM7
```

The tool forwards the firmware's calibrated thrust, brake, yaw, pitch and Xbox
button mask directly to the virtual Xbox 360 controller.

## Flying it with your PS5 controller (twin-lever mode)

Each stick is one engine lever, like the real ARC-1:

| DualSense | ARC-1 | Game gets |
|---|---|---|
| Left stick up / down | Left engine lever (+45° / −15°) | |
| Right stick up / down | Right engine lever | |
| Both sticks up | Both levers forward | R2 thrust |
| One stick higher than the other | Lever difference | L-stick X yaw |
| Both sticks down | Both levers behind idle | L2 brake |
| R2 / L2 | Roll grips forward / back | L-stick Y pitch |
| ✕ | Right thumb | ✕ boost |
| □ | Left thumb | □ drift / kinetic / knife edge |
| L1 | Left trigger | L1 ability |
| R3 or R1 | Bluejet button | R3 arm Bluejet |
| △ | Right trigger | ✕ boost (second boost button) |
| D-pad, Options, ○, Create | same | same |

Game rumble is forwarded to your DualSense.

The sticks spring back to centre, so stick position = lever position. The
real levers stay where you leave them; with the keyboard (below) they do too.

## ⚠ The game must not see the real DualSense

Otherwise the game reads both pads: your right stick moves the camera and R2
gives thrust directly, mixed with the ARC-1. Disabling Steam Input is not
enough if the game supports PlayStation controllers natively.

Install [HidHide](https://github.com/nefarius/HidHide/releases) once. The tool
then handles it for you:

- **On start** it hides your DualSense (USB and Bluetooth) from every program
  except itself. The window shows a green *"DualSense hidden from games"*.
- **On exit** it makes the DualSense visible again.
- If the tool ever crashes and the DualSense stays invisible, run
  `run.bat --unhide`.

Order matters: **start the tool first, then the game.** Games look for
controllers when they launch. While the tool runs, Steam and other programs
can't see the DualSense either.

## Keyboard and mouse (window must have focus)

| Key | Action |
|---|---|
| W / S, I / K | left / right lever (they stay put) |
| PgUp / PgDn | both levers |
| X | both levers to idle |
| Z / C | roll grips back / forward |
| Space or E, L-Shift, Q, B | boost, drift, ability, Bluejet |
| Arrows, Enter, Backspace, Tab | D-pad, Options, Circle, Create |
| Mouse | drag a lever |
| J | switch to the next gamepad |

## Options

```
run.bat --selftest     check the mixing maths against the expected podracer behaviour
run.bat --no-pad       preview only, no virtual controller
run.bat --no-hidhide   leave the DualSense visible to games
run.bat --unhide       make the DualSense visible again after a crash
run.bat --allow-xbox   accept a real Xbox controller as input (normally ignored,
                       so the tool never reads its own virtual pad back)
```
