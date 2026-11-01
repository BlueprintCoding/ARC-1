// PodWheel console v0.8: the pieces of the console with its panel, one per `piece`, for the 3D
// check page (docs/console/build_console_viz.py). World frame of cad/body.scad.
include <../../cad/params.scad>
include <../../cad/spring.scad>
include <../../cad/arm.scad>
include <../../cad/grip.scad>
include <../../cad/body.scad>

part = "none";
piece = "";
$fn = 32;

// head seat of each panel screw (flat seat in the sloping panel), as in tools/fastener_check.py
function seat(b) = let(p = pworld(b)) [p[0], p[1], p[2] + panel_t / cos(theta) - 3.4 * tan(theta)];
module m3x10() { cylinder(d = 5.5, h = 3); translate([0, 0, -10]) cylinder(d = 3, h = 10); }
module m3nut() difference() { cylinder(d = 5.5 / cos(30), h = 2.4, $fn = 6); translate([0, 0, -1]) cylinder(d = 3, h = 5); }

if (piece == "console") console();
if (piece == "panel")   panel();
if (piece == "screws")  for (b = panel_bosses) translate(seat(b)) m3x10();
if (piece == "nuts_r")  for (b = panel_bosses) let(p = pworld(b)) if (p[0] > 0) translate([p[0], p[1], p[2] - pnl_nut_cover - 2.4]) m3nut();
if (piece == "nuts_l")  for (b = panel_bosses) let(p = pworld(b)) if (p[0] < 0) translate([p[0], p[1], p[2] - pnl_nut_cover - 2.4]) m3nut();
