// Verifies experimental roof() support (--enable=roof)
linear_extrude(height = 3)
    square([36, 22], center = true);

translate([0, 0, 3])
    roof(method = "voronoi", $fa = 6, $fs = 0.5)
        offset(r = 2)
            square([30, 16], center = true);
