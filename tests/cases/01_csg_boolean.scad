$fn = 48;

difference() {
    union() {
        cube([30, 30, 12], center = true);
        translate([0, 0, 6])
            cylinder(h = 14, d = 18, center = true);
    }
    cylinder(h = 32, d = 8, center = true);
    rotate([90, 0, 0])
        cylinder(h = 40, d = 6, center = true);
}
