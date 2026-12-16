// Level-2 Menger sponge CSG boolean stress test
module menger_cut_2d(size, level) {
    difference() {
        square(size, center = true);
        if (level > 0) {
            for (x = [-1 : 1], y = [-1 : 1]) {
                if (x == 0 && y == 0) {
                    square(size / 3, center = true);
                } else {
                    translate([x * size / 3, y * size / 3])
                        difference() {
                            square(size / 3 + 0.01, center = true);
                            menger_cut_2d(size / 3, level - 1);
                        }
                }
            }
        }
    }
}

module menger(size = 30, level = 2) {
    intersection() {
        linear_extrude(size + 1, center = true) menger_cut_2d(size, level);
        rotate([90, 0, 0]) linear_extrude(size + 1, center = true) menger_cut_2d(size, level);
        rotate([0, 90, 0]) linear_extrude(size + 1, center = true) menger_cut_2d(size, level);
    }
}

menger(30, 2);
