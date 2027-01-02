// SPDX-FileCopyrightText: 2027 Edward Flick <directrix1@gmail.com>
// SPDX-License-Identifier: MPL-2.0
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

// HeadBot faces -Y, which is Godot's model front (+Z). X is its left, Z is up.
// Jaw swings on the ear bolts. Eyes turn about their centres.
$fn = 48;
eye = [0.27, -0.40, 0.42];
eye_r = 0.17;
hinge = [0, 0.22, 0];

module rounded(size, top, bottom, z) {
    hull() for (x=[-1,1], y=[-1,1]) {
        translate([x*(size.x/2-top), y*(size.y/2-top), z[1]-top]) sphere(r=top, $fn=top>0.1 ? 28 : 12);
        translate([x*(size.x/2-bottom), y*(size.y/2-bottom), z[0]+bottom]) sphere(r=bottom, $fn=bottom>0.1 ? 28 : 12);
    }
}
// Revolved profiles facing -Y avoid slow CSG in OpenSCAD.
module facing(y=0) translate([0,y,0]) rotate([90,0,0]) rotate_extrude($fn=48) children();
// A spherical cap on the eye, with a half angle in degrees.
module cap(radius, angle) facing()
    polygon(concat([[0,0]], [for (a=[angle:-angle/8:0]) radius*[sin(a),cos(a)]]));
module teeth(z) {
    for (i=[-2.5:2.5]) translate([i*0.115, -0.5, z])
        rotate([90,0,0]) hull() for (x=[-1,1], y=[-1,1])
            translate([x*0.03, y*0.025, 0]) cylinder(r=0.02, h=0.025, $fn=12);
}

part("HeadBot") {
    material("copper") rounded([1.2,1.0,0.8], 0.24, 0.05, [0,0.8]);
    material("porcelain") teeth(0.055);
    material("steel") {
        for (s=[-1,1]) translate([s*eye.x, 0, eye.z]) facing(-0.52)
            translate([0.125,0]) offset(r=0.012,$fn=12) square([0.1,0.045]);
        for (s=[-1,1]) translate([s*0.6, hinge.y, hinge.z]) rotate([0,s*90,0]) {
            cylinder(r=0.13, h=0.06);
            translate([0,0,0.06]) cylinder(r1=0.1, r2=0.07, h=0.05);
        }
    }
    material("rubber") translate([0,-0.1,-0.005]) cube([0.9,0.7,0.01], center=true);
    for (s=[-1,1]) part(s>0 ? "EyeLeft" : "EyeRight", position=[s*eye.x, eye.y, eye.z]) {
        material("porcelain") sphere(r=eye_r);
        material("iris") cap(eye_r+0.004, 26);
        material("rubber") cap(eye_r+0.008, 12);
    }
    part("Antenna", position=[0,0.05,0.78]) {
        material("steel") cylinder(r=0.025, h=0.3, $fn=16);
        material("iris") translate([0,0,0.33]) sphere(r=0.06, $fn=32);
    }
    part("Jaw", position=hinge) translate(-hinge) {
        material("copper") translate([0,-0.05,0]) rounded([1.16,0.9,0.32], 0.03, 0.16, [-0.34,-0.02]);
        material("rubber") translate([0,-0.1,-0.02]) cube([0.9,0.7,0.01], center=true);
        material("porcelain") teeth(-0.08);
    }
}
