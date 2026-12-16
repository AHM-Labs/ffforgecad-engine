// Tested with -D width=45 -D height=22 -D hole_d=10
width = 30;
height = 12;
hole_d = 6;
$fn = 40;

difference() {
    cube([width, 24, height], center = true);
    cylinder(h = height + 4, d = hole_d, center = true);
}
