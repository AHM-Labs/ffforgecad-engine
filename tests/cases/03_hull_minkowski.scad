$fn = 32;

union() {
    hull() {
        translate([-12, 0, 0]) sphere(r = 6);
        translate([12, 0, 10]) sphere(r = 4);
    }

    translate([0, 22, 0])
        linear_extrude(height = 4)
            minkowski() {
                square([18, 10], center = true);
                circle(r = 2.5);
            }
}
