// Multi-color 3MF export parity
$fn = 36;

color("#3F3F46")
    cube([40, 28, 4], center = true);

color("#B45309")
    translate([0, 0, 7])
        cylinder(h = 10, d = 14, center = true);

color("#2563EB")
    translate([12, 0, 6])
        sphere(r = 5);
