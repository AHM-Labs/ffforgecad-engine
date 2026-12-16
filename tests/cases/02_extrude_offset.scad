$fn = 48;

union() {
    linear_extrude(height = 24, twist = 90, slices = 24, scale = 0.8)
        offset(r = 2)
            square([14, 14], center = true);

    translate([35, 0, 0])
        rotate_extrude(angle = 360)
            translate([10, 0, 0])
                circle(r = 3);
}
