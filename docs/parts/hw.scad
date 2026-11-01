part = "";
$fn = 64;
M = "#9aa1a9"; S = "#c39a3c"; P = "#3d4248";
module hexagon(af, h) cylinder(d = af / cos(30), h = h, $fn = 6);
module socket(d, len, hd, hh) color(M) { difference() { cylinder(d = hd, h = hh); translate([0,0,hh*0.4]) cylinder(d = d*0.55, h = hh, $fn = 6); } translate([0,0,-len]) cylinder(d = d, h = len); }
module hexbolt(d, len, af, hh) color(M) { hexagon(af, hh); translate([0,0,-len]) cylinder(d = d, h = len); }
module nut(d, af, h) color(M) difference() { hexagon(af, h); translate([0,0,-1]) cylinder(d = d, h = h+2); }
module nyloc(d, af, h) { nut(d, af, h*0.7); color("#2b5fb0") translate([0,0,h*0.7]) difference() { cylinder(d = af*0.98, h = h*0.3); translate([0,0,-1]) cylinder(d = d, h = h); } }
module bearing(od, id, w) { color(M) difference() { cylinder(d = od, h = w); translate([0,0,-1]) cylinder(d = id, h = w+2); }
  color("#2a2d31") translate([0,0,w-0.05]) difference() { cylinder(d = od*0.85, h = 0.2); translate([0,0,-1]) cylinder(d = id*1.5, h = 3); } }
module spring(od, wire, len) { coils = max(4, round(len / (wire * 2.6))); color(S)
  linear_extrude(height = len, twist = 360 * coils, slices = coils * 30, convexity = 10) translate([od/2 - wire/2, 0]) circle(d = wire, $fn = 12); }
if (part == "b608") bearing(22, 8, 7);
if (part == "b623") bearing(10, 3, 4);
if (part == "m8bolt") rotate([0,90,0]) hexbolt(8, 80, 13, 5.3);
if (part == "m8nyloc") { nyloc(8, 13, 8); translate([20,0,0]) color(M) difference() { cylinder(d = 16, h = 1.6); translate([0,0,-1]) cylinder(d = 8.4, h = 4); } }
if (part == "m4x35") rotate([0,90,0]) socket(4, 35, 7, 4);
if (part == "m4x12") { rotate([0,90,0]) socket(4, 12, 7, 4); translate([-8,12,0]) rotate([0,90,0]) nut(4, 7, 3.2); }
if (part == "m5") { rotate([0,90,0]) socket(5, 35, 8.5, 5); translate([0,13,0]) rotate([0,90,0]) socket(5, 25, 8.5, 5); translate([-12,26,0]) rotate([0,90,0]) nut(5, 8, 4); }
if (part == "m3x16") rotate([0,90,0]) socket(3, 16, 5.5, 3);
if (part == "m3x10") rotate([0,90,0]) socket(3, 10, 5.5, 3);
if (part == "grub") color(M) difference() { cylinder(d = 3, h = 3); translate([0,0,1.5]) cylinder(d = 1.7, h = 2, $fn = 6); }
if (part == "sp_thrust") spring(9, 1.0, 36);
if (part == "sp_brake")  spring(10, 1.4, 34.4);
if (part == "sp_click")  spring(8.3, 0.8, 13);
if (part == "sp_twist")  spring(5.4, 0.4, 10.9);
if (part == "sp_gate")   spring(7.5, 1.1, 16);
if (part == "pot") { color("#1d6b3a") translate([-8,-8,0]) cube([16, 16, 7]); color(M) { cylinder(d = 7, h = 12); cylinder(d = 6, h = 22); }
  color("#c8c8c8") for (x = [-5, 0, 5]) translate([x, -8, 2]) rotate([90,0,0]) cube([1.5, 0.5, 7]); }
if (part == "button") { color("#303338") cylinder(d = 16, h = 3); color("#303338") translate([0,0,-12]) cylinder(d = 12, h = 12); color("#c43a2f") cylinder(d = 11, h = 7);
  color("#c8c8c8") for (x = [-3, 3]) translate([x, 0, -18]) cube([1, 0.4, 6], center = true); }
if (part == "toggle") { color(P) translate([-6.5,-4,-11]) cube([13, 8, 11]); color(M) { cylinder(d = 6, h = 7); translate([0,0,3]) nut(6, 8, 2); rotate([-20,0,0]) cylinder(d1 = 2.6, d2 = 3.2, h = 18); } }
