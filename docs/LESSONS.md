# Lessons learned — first prototype

What building prototype 1 (October 2026, Bambu Lab A1, PETG HF) taught us,
and what changed because of it. Newest first inside each section.

## Before anything goes to the printer

Run both checks on every changed part, and look at the result before printing:

```
python tools/check_stl.py          # size, watertight, flat base, edges over nothing, thin skins
python tools/fastener_check.py     # every screw against the assembled parts
```

`tools/bambu_plates.py` also warns about hanging edges on parts printed
without support. New screws go into the `F` table in `fastener_check.py`
when they are designed, not after.

## Screws and nuts

**1. The grip head's cross bolt didn't fit (2026-10-19).** The hole was 40 mm
long through a head that is 41.5 mm wide at that height. It stopped 0.75 mm
under the surface on both sides, and an M4 × 35 + nut can't span 41.5 mm
anyway. The printed head was fixed by hand (4.5 mm drill through, 7.5 mm
counterbore for the head, ~6 mm for the nut). The CAD now has a 5 mm
counterbore and a 5 mm hex trap.
*Cause:* sized by mental arithmetic, never measured against the part.
*Fix:* `tools/fastener_check.py` measures it. For each screw it checks:
- the hole is clear from head to tip
- the head has a flat seat
- the nut's trap is where the nut must be
- the tip doesn't run into anything
- for screws that move with the lever, or that the lever passes, all of
  this holds at -15°, 0°, 25° and 50°

**2. The audit after it found eight more problems, all fixed before printing.**
They fall into five patterns worth remembering:

- *A nut trap must be loadable, and must face the load.* The thrust tube's
  trap sat behind a 3.4 mm gap, and an M5 nut is 4.2 mm thick. In both tubes
  the spring pushed the nut *out* of its trap. Now the nut sits with solid
  material outboard, and drops in through a slot from above, the way the
  gate's trap already worked.
- *Heads and tips need room in the assembly, not just in the part.*
  - The crank roller axle's head ran into the outer wall, which sits 0.5 mm
    from the crank plate, and its tip ran into the bulkhead. It is now an
    M3 × 16 in from the roller side, threaded into the plate.
  - The click and gate roller axles' heads and nuts didn't fit the sleeve
    and window. They are now M3 × 10 threaded through both cheeks, with room
    for the head: a lower click sleeve, and a slot along the gate housing.
  - A drive pin's tip touched the brake tube by 1 mm at idle. The pod now
    has a clearance cut there.
  - The decorative cap sat on the drive-pin heads. It now has a clearance
    ring on its underside.
- *Set preload with a screw fully in, not with "n more turns".* The idle-click
  M5 × 25 would have hung 13 mm below the pod. The gate's "touch, then
  3 turns" closed the spring up at the front stop. Both are now an M4 × 12
  fully in, which gives the designed preload.
- *Vertical screws through sloped faces need flat seats.* The lid, panel and
  head-cover screw heads sat on slopes or on the cover's hub. Each now has a
  6.5 mm flat seat.
- *A collar against a bearing touches only the inner ring.* The crank's 8 mm
  collar would have rubbed the 623's outer ring. It now ends in a 5 mm boss.

**3b. A screw that has to clamp never threads into the print (2026-10-24).** Three failures in one
day, same cause: the twist grip's grub threaded into TPU (it stripped and the grip pulled off the pot,
5u); the coupler's two grubs threaded into PETG (they stripped before gripping the bolt, so the coupler
slipped under the click, 5v); the console panel's screws threaded into tall PETG columns (one snapped,
5w). Fixed with a PETG hub in the grip, a coupler driven by the nyloc's hex, and captive M3 nuts.
- *Drive by shape before friction.* The coupler that sits over the nyloc (a 12-point pocket) can't
  slip; two screws pressing on a thread can.
- *A screw that clamps goes into a nut or a hard insert.* Printed pilot holes are fine only for light,
  rarely opened parts (lids, caps).
- *A long thin boss is a lever.* Put the boss on a wall, short, with a gusset.
- *Threadlocker doesn't fix a slipping screw*, and it cures badly in plastic threads. It was suggested
  too early here; it is for a metal thread that shakes loose, at final assembly.

**3. Use the hardware you have.** The first fix list asked for new screw lengths
(M5 × 12, M5 × 8, M3 × 10 grubs). Every one could be redesigned around the
100-packs already bought (M4 × 12, M3 × 10, M3 × 16). Before printing, the
printed parts are free to change, but a shop trip isn't.

## Printing

**4. Print a tolerance test piece first, in the real parts' orientation**
(`cad/test_fit.scad`). One 2 h print set every fit in `cad/params.scad`:

| Fit | Size | Result |
|---|---|---|
| 608 pocket | 22.30 | Firm push, and it comes out again. 22.15 needed force. |
| M8 through the arm and coupler | 8.2 | Slight friction, no play |
| Pot socket, knurled 5.9 mm shaft | 6.1 | 6.0 is very hard, 6.2 a soft friction |
| MTS-102 toggle hole | 6.6 | — |
| M8 hex pocket, M5 and M4 nut traps | as designed | — |
| M3 into a 2.6 pilot | 2.6 | Tight but fine |
| M4 into the crank's pilot (2026-10-19) | 3.3 printed as 3.1: too tight. Drilled to 3.5, the M4 threads firmly. Now 3.7 in CAD | — |

**5. An outward step on the face that lies on the bed prints over nothing.**
The arm's 1.5 mm "bevel" step left a stringy edge all around its bed face
(plate 1). That face now has a 45° chamfer. The same check caught the pod's
panel line and vents (flat 1 mm roofs over air), which now have 45° roofs.
`check_stl.py` lists every "hanging edge": a border where the wall above
starts in the air. Hole roofs and bridges aren't counted.

**5b. A round hole lying on its side sags at the top, so the spring tubes are teardrops (2026-10-19).**
The plungers slide in the 10.6 mm tubes with 0.2 mm clearance, and an unsupported
hole roof droops 0.2–0.4 mm. The tube bores now have a 45° roof cut flat 1 mm above
the circle (a 2.4 mm bridge). The drive-pin slots in the outer wall are 0.4 mm deeper
on the pivot side for the same reason; their ends (the lever stops) didn't move.
Caught before plate 2 was printed: the plate project was also older than the
last pod change, so rebuild plates after every STL export.

**5c. Sliding fits need 0.3 mm a side on paper (2026-10-19).** Holes print 0.2–0.3 mm
small (608 pocket 22.30 for a 22 bearing, a 3.3 pilot came out 3.1), so the 0.2 a side
the sliders had would have left almost nothing. Caught before the pods were printed:
- spring tubes 10.6 → 11.0 (brake spring 10.0 OD), pistons and seats = bore − 0.6
- click sleeve and gate housing 12.4 × 16.4 → 12.6 × 16.6 (click plunger 12 × 16), gate window 11.6
- click plunger spring pocket 8.6 → 9.0 (D11742 spring, 8.3 OD)
- 45° cone under the plunger pistons (printed upright, the flat ledge would droop)
`fastener_check.py` checks screws, not sliders: list every sliding pair before printing
and compare it with the measured shrink.

**5d. The grip cross bolt crossed the wire path (2026-10-19).** The M4 bolt ran straight
through the middle of the 8 mm wire hole in the peg, so the wires had to be split around
it and the bolt pushed past them (hard, and it can pinch a wire). The wires now jog into a
groove on the peg's outer face beside the bolt; the head is unchanged. The right arm
(plate 1) keeps the old path. *Check wires against screws too, not just screws against plastic.*
v0.7 dropped the cross bolt, but the jog stayed in the arm until the user asked why
(2026-10-21); the channel is straight again. *When a part goes, remove whatever only
existed for it in the same change* (see "How we work").

**5e. The wire slot reached the pod's rim and left a torn 0 mm skin (2026-10-19).** The
wire arc slot in the outer wall had its top at piv_z + 24 + 4 = 88, exactly the lid split,
so the slicer made a paper-thin top over it that printed as loose flaps (right pod,
usable). The wire exit is now at `wire_r = 20` in `params.scad`, shared by the arm and the
pod so they can't drift apart, which leaves a 4 mm roof. Inside the wall the slot's top
became a shallow arch, so it has 45° sides up to a short flat bridge. The right pod and
right arm both keep r = 24 and match: reprint them as a pair or not at all.
`check_stl.py` now casts rays along X, Y and Z and warns about solid spans under 0.6 mm
(**thin skin**); it flags the printed pod. Known harmless ones are listed in
`KNOWN_SKINS` with the reason. *Check every cut that ends near a face: the rim, the lid
split, the bed.*

**5f. Two parts couldn't go in the way the guide said (2026-10-19).** Found while making
the guide's 3D animations, which move every part along its real path:
- The afterburner gate plunger (12 × 16) could never enter its housing: the only opening
  was the 11.6 × 10.6 window towards the pivot. The bore is now open at that end, and two
  M3 × 16 pins across it are the stop. The right pod (printed) has the closed housing.
- The idle-click plunger drops into its sleeve from above, which the coupler disc covers,
  but the guide fitted the coupler first. The click now goes in before the coupler.
`fastener_check.py` checks that screws fit, not that a part can reach its place.
*For every part, say where it comes from and check that the path is clear; the 3D steps
in the guide (`docs/guide/build_anim.py`) do exactly that.*

**5g. The click plunger's roller couldn't sit on its axle (2026-10-20).** Found when
fitting a 623 into a printed click plunger: the floor between the cheeks was the top of
the base (z = 9), the axle hole was at z = 13, and a 623 has a 5 mm radius, so the roller
sat 1 mm too high and the M3 couldn't pass through it. The floor is now cut down to 0.5 mm
under the roller; the axle stays at 13, so the pods, the gate and the click sleeve don't
change. Plate 13 reprints the 4 click plungers. The guide's model drew the bearing on the
axle and never checked it against the plunger, and no check looked at bearing-in-part fits.
*Check every bearing and roller against the part that carries it, not only the screw.*

**5h. The console was never designed around the parts actually bought (2026-10-21).** The
BOM said "Arduino Micro (or Pro Micro)", but the console only had two 36 mm rails sized
for a Pro Micro. The Arduino Micro (48 × 18, micro-USB) that was ordered doesn't sit in
them, the PCF8574 had no place at all, the USB window (14 × 11) fits the plug body but
nothing holds the cable, and WIRING.md said what connects to what but never how (solder,
breadboard, connectors). Its 5 V / GND stripboard wasn't on the prototype BOM either.
*Every "or" in the BOM is a design decision: pick one, or design for both. Once a part is
ordered, check the CAD against that exact part (size, ports, holes), electronics included,
and say how every wire is joined.*

**5i. The grip was designed around a pot and a hand it never saw (2026-10-21).** The
WH148 pot has a small board on its back that sticks 4.3 mm past the body; the axle bore
only fitted the body, so the pot couldn't go in. The head put the thumb button on top,
but photos of the real grip showed the hand wrapping the head: the palm sits on top,
the thumb lands on the inboard face, and the cover's small cross window hid the trigger's
nut. Fixed in v0.7 (`cad/grip.scad`): slot for the board in the axle tip, thumb button in
the cap, bigger opening, rounded edges, neck over the arm.
*Model bought parts from the part in hand (measure the odd bits, like a board or a tab),
and check ergonomics with a photo of a hand on the printed part before the next print.*
The first v0.7 head also had the twist spring groove ending exactly where the cavity
began (both at x = 8): a floor of zero thickness is just a hole, and the thin-skin check
can't see it. The user spotted it in the 3D view. Now 2 mm of floor, checked by cutting the
groove's outline just below its floor out of the head (must leave nothing).
*Two cuts that meet at the same coordinate are an opening, not a wall: give every pocket
a floor dimension and test it.*

**5j. A test piece cut from a big part can cut off pieces that hold on elsewhere (2026-10-21).**
Plate 16's gate test piece came off the bed with a loose half-cylinder: the cut box clipped
half of a lid screw boss (x 176, y 50), which in the real pod is joined to the walls outside
the box. The checks passed it, because each piece was closed and stood on the bed.
`check_stl.py` now lists every separate body: one starting above the bed fails, one on the
bed is a warning, and a sealed void (two pod vents closed off behind the gate housing) is
only listed.
*A test piece must be one body: read the body list before printing a cut-out.*

**5k. Plate 14 printed two right grip caps (2026-10-21).** The v0.5 head cover was a
round disc, so `grip_head_cover_x2` (two identical copies) was right. The v0.7 cap is
the inboard slice of the head itself: the head's outline, the front flat on one side,
the thumb hole 8 mm towards the back. That makes it handed like the head, but the export
kept the old "2 identical copies" file, and nothing checked it. A right cap can't go on
the left head: flipped over, its nut recess and chamfer face out. Now there is
`grip_head_cover_right` and `_left` (plate 18 prints the missing left one), and
`check_stl.py` fails any `*_xN` part without a mirror plane.
*When a part changes shape, check again whether it is still the same on both sides. A
copied part (`_xN`) must be symmetric; otherwise it gets a right and a left file.*

**5l. The right pod's lever had play on the M8 (2026-10-21).** The coupler stopped
~5 mm short of the bulkhead bearing, so nothing clamped the stack. The guide said to
thread the coupler on "by turning the arm", but the drive pins go in one step earlier
and stop the arm from turning round, and a new nyloc's nylon ring is too stiff to turn
through a printed coupler by hand. The guide now says: break the nyloc in with a spanner
first, hold the arm, turn the coupler until its hub sits on the bearing, and check that
no thread shows.
*Walk through each step in its real order with the parts already fitted: an instruction
can be impossible because of an earlier step.*

**5n. The coupler: no grip, a loose bolt head and a grub that fell out (2026-10-22).**
Three things found putting the right coupler on:
- The only thing to hold was the 40 mm disc, by hand, against the nyloc's nylon ring.
  That is probably also why the coupler first stopped ~5 mm short (5l). The small end
  is now a hex (17.3 AF, inside the old Ø20, so it sweeps no new space) for flat pliers.
- The arm's hex pocket for the bolt head was 13.3 AF, so the lever turned a little
  before it caught the bolt: the real head is 12.78. Now 12.93, snug: the nyloc pulls the
  head in (`m8_head_af`, `m8_head_fit` in `cad/params.scad`).
- The lock grub's 5 mm hole ended 0.1 mm past the disc's bed face, so it was open
  where the part lies on its supports, with 1.2 mm of thread wall, and the grub kept
  coming out. The nyloc slot moved 2 mm towards the pot (`coupler_nut_x` 126 → 124),
  the grub to x 135.8 and its hole down to 3.6: 1.4 mm to the face, 1.7 to the nut.
  `tools/fastener_check.py` now checks the grub too.
*A hole near a face that is only one number away from breaking through: check its
distance to every face, not just that the screw reaches.*

**5o. The idle click depended on how far a nut screwed on (2026-10-22).** The nyloc sat
in the coupler, so tightening the stack meant turning the coupler, and the click notch
ended wherever the thread stopped (right pod: no click). v0.7 separates the jobs: the
nyloc clamps the stack on its own washer against bearing 2, and the coupler is a sleeve
locked by 2 grubs at whatever angle puts the notch on the roller with the lever at idle.
*A part that must end at a set angle can't also be the part that tightens a thread.*

**5p. Two things found splitting off the bulkhead (2026-10-22).** The bulkhead became its
own part (rails on the floor, 2 × M3 × 10 from below into nuts): its 608 pocket now prints flat
and round, and bearing 2 goes in on the bench. Running the clash check on the springs at full
travel for the new rails showed an older fault: the thrust plunger's head reached the tube's
mouth at 48.6°, so it, not the drive pins, was the front stop, and the spring load went into
the tube. The mouth now sits clear of the head at full travel (`u_mouth` in `cad/spring.scad`).
*Check every moving part at both ends of its travel against everything near it, not only
against the part that changed.*

**5w. A panel screw column snapped (2026-10-24).** The console's 4 panel screws threaded into the top
of 8 mm columns standing up to 80 mm from the floor. Tightening one snapped it. Same story as 5u and
the coupler grubs: a screw that clamps, threaded into the print. Now short blocks on the side walls
with captive M3 nuts (plate 24). *A long thin column is a lever: put a screw's boss on a wall, short,
and thread into a nut.*

**5v. The idle click had the gate spring (2026-10-24).** Bench test: the lever came to rest ~±2°
either side of idle depending on where it came from, and the click caught from one side only. The
spring under the click plunger was 1.1 wire, 15.9 long, 5.1 ID: the gate's D12098E (10.35 N/mm,
7.5 OD), not the click's D11742 (0.8 wire, 8.3 OD × 13, 2.83 N/mm). 3.7 × stiffer, longer and loose
in the 9.0 pocket, it pushed the plunger crooked. Second time springs went into the wrong place (5m).
*Every spring gets identified by wire, length and diameter in the guide step that fits it, and is
checked with calipers before it goes in.*
With the right spring back in, the coupler still slipped: its 2 M3 grubs thread into PETG and
stripped before they gripped the bolt (even M3 × 16 wouldn't tighten). The old coupler with the nyloc
in a pocket didn't slip at all (front stop 51.0° for 50). Plate 23: the coupler rides on the tightened
nyloc through a 12-point pocket (every 30°); its angle is set by tightening the nyloc a little more,
and it clamps nothing. *Drive by shape, not by a screw's friction; a screw that must clamp threads
into steel, never the print (5u, 5v).*

**5u. The twist grip slipped on its pot and came back to idle lazily (2026-10-24).** Right grip on:
the M3 × 3 grub turned "into nothing" against the pot shaft and a hard pull took the grip off. The
grub threaded straight into the TPU grip: 3 mm of TPU thread strips, and TPU gives under the grub's
tip, so it never clamps. M3 → M4 changes nothing in TPU. Also, the two twist springs (10.9 long) had
12.4 mm each in the groove: 1.5 mm loose each side, no centring force within ±5° of idle. Fixed: a
PETG pot hub (16 hex) in a pocket at the grip's closed end takes the shaft and the grub, as the
coupler does; PETG shims at the groove ends take up the gap and preload the springs (plate 22,
0.4 h; the TPU grip is reprinted with the pocket, plate 20). Since 5t the grip is held axially only by
the pot shaft: a hard pull loads the pot.
*Never thread into TPU or clamp on it: a hard insert carries every screw. Check a spring's free
length against its pocket: zero preload is a dead band.*

**5t. The grip couldn't go on over its retainer (2026-10-24).** The retainer (31 mm) is screwed to
the axle tip first, then the grip slides on over the axle, through its 27.1 mm bore. It never could:
a 31 mm pocket at the far end of the grip, behind a 27.1 bore, has no way in. It dates from v0.1 and
no check walks the assembly order. Fixed: the retainer is the axle's size (26.5); its two screw
heads stand 0.2 proud and squeeze past the TPU. Plate 21 (10 min); the printed grip is unchanged.
*For every part, follow the path it takes to its place, in assembly order, past everything already there.*

**5s. The idle click and the gate snapped instead of clicking (2026-10-23).** Right pod assembled:
it works, but the idle click came "when it felt like it", and tightening its screw killed the click
and left only the roller rumbling on the disc. The gate held ~1 mm on what felt like friction, then
gave and its plunger clacked. The user's read: the plunger's guide is too short. Right: the 9 mm
plunger body was guided over ~7.6 mm of its sleeve with 0.3 mm a side, so the sideways push of the
disc or cam on the roller tipped it ~5 deg (1+ mm at the roller), it jammed, then let go. And the
V-notch (2.6 square, 3.7 wide) only let the 10 mm roller drop 0.35 mm on its edges: no detent to
speak of. Fixed: two legs behind the plunger, either side of the seat (guided ~13 mm, one part for
the click and the gate), and a 5.2 notch (7.4 wide) the roller sits in on both flanks, 1.6 mm up.
The gate's wall itself is meant (the 4 deg step); the clack is not.
*A plunger pushed sideways needs to be guided for longer than it is wide; and a detent is sized
against the roller that drops into it, not drawn by eye.*

**5r. The crank sat crooked (2026-10-23).** The crank plate hung on its two drive pins,
threaded into it, and both sit below the axis. Screwing them in pushed its bottom off the wall
(the user saw it), and its top rocked about the line through them. The v0.7 hole change
(13 → 12.4 on the spacer) only centred it. My first redesign put M4 nuts on the pins to pull
the plate onto a ring at its centre. The user saw it was the same mistake turned round: anything
that grips the plate at the pins tips it. Now the pins only slide through plain holes, and the
nyloc squeezes the plate between a ring and a flanged spacer, both on the bearings' inner
races, so it sits square to the bolt. The ring is loose and goes in first: fixed to the plate it
would stand 3.5 mm proud, and the plate could not drop past the full-height outer wall.
*A part that turns with a shaft is set by faces square to the shaft, not by screws off to one
side of it.*

**5q. A peg screw split the brake piston (2026-10-22).** The M3 × 10 peg's pilot hole
stopped at the piston's axis, so the screw hit the bottom while its head was still 2 mm
above the tube. "Fit the peg" read as "screw it down", and the last turns wedged the tip
into the blind end, across the layers (the plunger prints standing up). The hole now runs
to 1.7 mm above the far side, deeper than the screw can reach once its head touches the
tube. The guide now says how far to turn it. The user also hadn't noticed the two plungers
differ: they now carry a T or B on the head, and each guide step shows the printed parts.
*A screw's stop is a face it lands on, never the bottom of a hole. Parts that look alike
get a mark you can read in the hand.*

**5m. The return springs went in swapped (2026-10-21).** The thrust and brake springs look
alike (36 vs 34.4 mm, 9 vs 10 mm OD). Swapped, the stiff brake spring sat in the long
thrust tube: squeezed to ~20 mm at idle, solid at 18.4 mm. The lever could only go ~5°
forward, the brake felt soft, and the thrust peg carried ~90 N instead of ~33 N. The
guide named the springs but didn't say how to tell them apart in the hand. Now it does:
length and wire thickness.
*When two bought parts look alike, the guide gives a check you can do with the part in
hand, not just its part number.*

**5x. Plates keep old parts after a redesign (2026-10-24).** Plate 6 (left arm) still carried the
grub-locked coupler after the coupler was redesigned and its new version put on plate 23. Caught only
when the plate was re-sliced for printing. *When a part changes, search `tools/bambu_plates.py` for
every plate that carries it, and re-slice those plates in the same change.*

**5y. The pod's lid screws stood on 88 mm columns (2026-10-26).** Same as 5w: four d 9 columns from the
floor to the lid, the M3 threaded into their tops. The user asked for the console's fix. Now each screw has
a short block on a wall under the lid with a 45° gusset and a captive M3 nut; the console-side pair sit in
the front and back corners, which stay full height in the body (the lid's walls are notched there). Two
things found on the way: the left plungers printed on plate 12 still had the blind peg pilot of 5q (the
user caught the thrust one); and running the screw's clearance hole down through the gusset left a sliver
that Bambu flagged as a floating region, though `check_stl.py` passed it. *Slice before calling a part
done: read Bambu's warnings too. When a fix goes into one part, look for the same pattern in the others
(5w → 5y).*

**5z. The left thrust plunger snapped at the root of its neck (2026-10-31).** First tests, on a push
forward: clean break where the d 6 neck meets the head. The user put it at that junction. Cause: the
roller swings on a 20 mm arc, so at the 45° stop it pushes 5.9 mm *above* the neck axis (7.1 at the CAD
50°) while the spring pushes on the axis: ~240 N·mm of bending at the root. The plunger prints standing
on its head, so that bending pulls the layers apart, at a sharp corner: ~25 MPa, PETG's layer bond.
Fixed: the neck had no job (at idle it sat in the empty travel gap; pushed, it entered bore the piston
had already slid through), so on the user's question the plunger is now one d 10.4 cylinder, the piston's
size, from head to tail, with a r 0.7 fillet into the head, printed solid (6 walls, 100 %): ~2.7 MPa, and
guided over its whole length. Same outside size; no clash with the pod up to 15.7 mm push (stop 15.3).
Before/after viewer: `docs/plunger/`. Plate 30 reprints both thrust plungers.
*A face pushed by something that moves on an arc takes the load off-axis: check where the contact sits
at the end of travel, and the bending that puts on the root, especially across the layers. And ask what
a thin section is for: if nothing needs the room, leave it full size.*

## Mechanism and feel

**M1. The twist grip can't centre against its own pot (2026-10-24).** With 3.5 mm shims (no dead
band, springs preloaded) the grip still stopped off centre. The two soft springs (0.51 N/mm at
16.5 mm) give ~2.4 N·mm per degree; a WH148 pot takes ~5–20 N·mm just to turn, so it holds the grip
2–8° away from centre. The grip's weight (~3 N·mm of drag) mattered less. *Put the numbers side by
side at design time: centring torque per degree vs the drag of everything it turns (sensor, seals,
TPU rubbing).* A contactless sensor (AS5600, analog out) removes the drag; v0.8 grip made it lighter
meanwhile.

**M2. The real lever is not the CAD lever (2026-10-24).** Measured on the right pod: front stop 45°
and brake 20° from idle (CAD 50 / 15: idle sits ~5° forward), the gate wall ~11° before the front
stop (CAD 10), and the pots give ~235° electrical, not the 270° assumed. The firmware's angles came
from the CAD. *Never hard-code a mechanical angle: calibrate against the real stops and the real
gate wall.* Now `firmware/calibration.json` (raw idle, both stops and the gate wall per lever),
written by the bench app's guided calibration, compiled in and taken by the board.

**M3. A safety check built on design numbers rejected the real part (2026-10-24).** The on-controller
calibration refused a lever whose brake/forward ratio was off by more than 40 % from 15/50; the real
lever is 20/46. *A sanity check must allow the measured spread, not just the drawing.*
(`CAL_RATIO_TOL` 0.4 → 0.6.)

**6. Bambu Studio, driven from `tools/bambu_plates.py`.**
- Auto-arrange packs the parts so tight that brims and tree supports collide
  ("G-code conflicts"). The script lays the parts out in rows, 12 mm apart
  (16 mm on plate 1), and undoes the arrange's rotations.
- Two parts with tree supports on one plate also conflict, so the two grip
  heads print on separate plates.
- Turn the prime tower off for single-filament plates.
- The command line doesn't resolve the presets' `inherits` / `include` chains:
  without the script's flattening it slices with generic gcode and PLA
  temperatures.
- Per-part settings go into `Metadata/model_settings.config`.

**7. Tree supports:** let the part cool before snapping them off. PETG supports
come away clean when cold.

**8. TPU on the A1 with an external spool:** swap the spool on the same holder.
If the TPU buckles in the AMS lite hub, feed it straight to the toolhead.

## Electronics (breadboard bench test)

**9. The PCF8574T answers at 0x20**, the PCF8574AT at 0x38. Check the chip
marking (`PCF_ADDR` in `config.h`).

**10. A pot that floors at mid-scale (2063 of 4092) means its GND isn't at GND.**
Here it was a split breadboard rail. Check the rails before the wiring.

**11. WH148 pots:** snap off the anti-rotation tab. The knurled split shaft is
5.9 mm.

**12. One wire for parts in different places needs a planned branch (2026-10-19).**
The harness table said "black: GND for both pots and both grip buttons", but in the
grip head the buttons sit in the head and the twist pot sits 85 mm away at the axle
tip. Black was soldered to the buttons and didn't reach the pot, so the spare purple
wire became the pot's GND. A missing GND also looks like a dead part on the bench:
buttons never register and a pot reads a flat 4092.
*Fix:* for every shared wire (GND, +5 V), the guide says where it splits and how:
a short jumper from the button's GND leg to the pot (~10 cm, down the axle), or its
own wire. Check each GND with a continuity beep before the bench test.

**13. A floating analog input copies the channel read just before it (2026-10-24).** The twist
reading followed the lever, opposite way, and didn't move when the grip turned: the twist pot's
wire was on the wrong pin, so A3 floated and showed the lever's voltage left on the ADC. The debug
print showed the twist *after* `INVERT_TWIST_R`, which made it look like a real, mirrored signal.
*Two unwired inputs that track a wired one are floating, not coupled. Print raw values before any
inversion; check a new axis by moving it alone, everything else still.*

**14. A toggle switch closes on the side away from its lever (2026-10-24).** ARM read "armed" with
the lever down: the wire was on the throw under the lever. Lever up connects the middle pin to the
bottom pin. Also intermittent flicks in the log (on/off within 0.1 s): a loose solder joint.

**15. An LED that ignores the firmware is wired across the supply (2026-10-24).** It stayed on with
pin 1 low. Anode (long leg) through the resistor to the pin, cathode (flat side) to GND, nothing to
5 V. 330 Ω was far too bright: brightness is now software PWM on Timer3 (pin 1 has no hardware PWM),
set from the bench app and kept in EEPROM.

## Assembly

**A1. The arm's wire channel is sized for the wires, not for threading them (2026-10-27).** Pushing the
grip harness (10 wires) in at the exit hole on the arm's inner face (d 7) and up the channel (d 6.5,
two bends: elbow and peg) to the top of the peg was a fight: the bundle only just fits, and the wire
ends catch at each bend and at the small hole. *A wire guide must let the bundle through with its
loose ends and a pulling string, not just hold it once it's in.* Next arm: a much larger opening
and channel, and a small printed part that slides in after the wiring to close the opening back
down around the bundle (it also keeps the wires from rubbing on the arc slot's edge). Same check for
the pod's arc slot (d 8) and the grip axle's channel, which the same bundle goes through.

## Bench testing

**B1. Know what is mounted before reading a run (2026-10-24).** Two auto tests measured "twist range"
and "lever → twist coupling" while the grip was off and the pot shaft was turned by hand: ±150° and a
−8.8° "coupling" that was the hand. Both were reported, then withdrawn. *Before interpreting a run,
ask what is fitted; each test step says what it needs (grip on, lever free).*

**B2. A slipping part fakes a calibration error (2026-10-24).** With the coupler slipping, the pot
read the lever travel 4 % short and that was taken for the pot's scale; with the coupler fixed it
read 14 % long. *Rule out slip first (a marker line across the two parts), then measure scales.*

**B3. A phone level loses the sign past vertical (2026-10-24).** It read the brake as −92° once and
the stops without signs. *Measure only differences from idle, keep the phone in one orientation, and
use a known mechanical span (the two hard stops) as the reference.*

**B4. Log everything and let the logs decide.** `tools/benchview` logs every serial line and every
click. The logs found the floating pin, the coupler slipping on the brake side, the click spring
mix-up, the ARM flicker and the LED wiring, each in minutes.

**B5. Record a take with a comment, then read it (2026-11-01).** The emulator's *Record raw data*
keeps every board line (100 Hz: raw pots, firmware degrees, what the game got) and asks what you were
doing when you stop. Two "the yaw doesn't react" reports were read in minutes that way: once a
calibration whose front stop was short of the real one (C1), once the game's own stick deadzone (C3).
Every slider change and *M* mark is in `tools/virtual/logs/`, so a good setting can always be found again.

## Controls and tuning in game

First runs of the real ARC-1 in Galactic Racer (2026-10-31 → 11-01), through the emulator in
`--serial` mode (board on the debug build, the PC drives the virtual Xbox pad).

**C1. Bad feel was a bad calibration, three times (2026-10-31).** "Stuck at + and no brake": the left
calibration had idle outside brake…front (`lo 3193 > mid 3136`), the brake step was read in front of
idle. "39° then 50° at once": the right gate was saved past the front stop. "Small moves don't steer
in the afterburner": the left front stop was 3432, the lever reaches 3551, so everything past 3432
read 50.0°. *Check the calibration before tuning the mixing.* Guards now: benchview won't save a lever
whose brake and front are on the same side of idle, the firmware ignores a gate past the stop, and the
emulator's free-move calibration takes the real ends of the travel.

**C2. The "front stop" step stopped on the gate wall, on both levers (2026-10-31).** The guided steps
asked for the front stop, then the gate; the gate reading was always the further one. Benchview now
swaps them when that happens; the emulator's *Calibrate levers* doesn't use steps at all (you move
freely, it finds the stops, idle and the gate wall from where the lever paused).

**C3. The game has a ~0.22 stick deadzone and no setting for it (2026-11-01).** A twin-lever yaw lives
in small stick values: everything under 22 % was ignored, then the pod turned at once. Fix:
`YAW_MIN_OUT` = 0.22, any yaw starts there. It needs a small `YAW_DEADZONE` (0.01): at 0 the 0.1°
resolution flips the output between −0.22 and +0.22 with the levers held level.

**C4. 20 Hz is visible (2026-10-31).** The debug build printed every 50 ms and the virtual pad moved in
steps. Now 100 Hz (`SERIAL_PRINT_MS`); benchview keeps 20 Hz of it for its screen and log.

**C5. Rules that made sense on paper fought the pilot (2026-10-31).** "Past the gate counts as the
gate" (no swerve while boosting) meant no steering in the afterburner; one lever through the gate
toggled the afterburner by accident; the levers' back zone braked when the pilot wanted it to steer.
Now: yaw uses the whole travel, both levers through the gate latch the afterburner (held, steer
freely), both pulled back cancel it, braking is the right thumb (air brake). *Try a rule in game
before it goes in the docs.*

**C6. Firmware degrees are not real degrees.** The firmware maps the calibrated points to 0 / 40 / 50°.
On this build the gate is 28–32° real and the front stop 40–44°; in the afterburner zone 10 firmware
degrees are ~14° real on the left and ~11° on the right, so the same hand move steers a little less
on the left there. Recordings show both (`raw`, `deg`); use real degrees when comparing sides.

**C7. The left pot's idle drifts between sessions.** Same idle click read 3134, 2719, 2724, 2760 in
two days, and the left brake travel is half the right's (7–9° vs 19°). Suspect the coupler slipping
(B2). *Mark the shaft, pull the brake hard, see if idle comes back* before calibrating again.

**C8. Hotkeys don't reach a tool while the game has the focus (2026-11-01).** The deadzone probe waited
for F8 and never got it. Use the controller itself: any ARC-1 button now stops the probe.

## How we work

- Claude makes the engineering calls and flags the hidden problems; the user
  gives the intuition (see STATUS.md decisions).
- Every change says which already-printed parts it affects. Here, only the
  right crank needed a reprint (plate 11, 30 min).
- No *new* part should need a drill to fit. A part that is already printed
  can be fixed by hand when that is quicker than a reprint.
- Prototype parts are modular. A big part keeps each critical feature (gate
  housing, pot mount, neck socket, button panel) in its own small insert, so a
  failure means reprinting the insert and not the whole part. The rules for
  each split:
  - Put it where little load passes, never across a load path (for example
    not across the grip axle or a crank arm).
  - Line the pieces up with a key or pins, not with screws alone, so that
    play doesn't add up between pieces.
  - Join with hardware we own: M3 nuts in slots for anything that clamps or
    gets opened often; printed pilots only for light, rarely opened parts (3b).
  - Keep each insert small enough to test print in under 1 h.
  The modularity is removed again once the design is stable.
- When a change removes a part or a constraint, search the CAD, docs and tools for
  what existed only because of it (detours, clearances, steps, renders) and
  simplify them in the same change. Ask the user when unsure.
- Code changes are checked by running them, not only by compiling them (2026-10-24). A text
  replacement anchored on a line that also existed in the new code made `ledBegin()` call itself
  (LED at 0 %), and shell heredocs turned `'\n'` into real line breaks twice. Anchor every
  replacement on text that occurs once, read the diff, compile both firmware targets, then run it on
  the board before saying it works.
- A tool's screen shows only this run's state. The bench app kept showing an upload error from an
  earlier test with the board unplugged, and its page missed the board's one-time hello (the LED
  slider stayed disabled). Clear results when a run starts; a page asks for the state when it opens.
