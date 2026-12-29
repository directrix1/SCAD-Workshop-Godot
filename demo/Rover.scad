// SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
// SPDX-License-Identifier: MPL-2.0
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

// Local X is right, Y is forward, Z is up. One unit = one metre.
$fn = 64;
module tire() {
    rotate([0,90,0]) cylinder(h=0.32,r=0.52,center=true);
}
part("Rover", body="rigid", mass=850) {
    part("Hull", position=[0,0,0.85], collision="custom") {
        material("enamel", scale=[2,2,2]) difference() {
            cube([2.4,4,0.9],center=true);
            translate([0,2,0.45]) rotate([45,0,0])
                cube([3,0.55,0.55],center=true);
        }
        collision("box") cube([2.4,4,0.8],center=true);
    }
    part("Turret",position=[0,0,1.3],collision="convex") {
        material("steel", scale=[4., 3., 2.], smooth=true) cylinder(r=0.85,h=0.6);
        part("Cannon",position=[0,0.68,0.3],collision="box") {
            material("steel",rotation=[90,0,0])
                rotate([-90,0,0]) cylinder(r=0.13,h=2.4);
            marker("Muzzle",[0,2.4,0]);
        }
    }
    for (side=[-1,1], end=[-1,1])
        part(str(end>0?"Front":"Rear",side>0?"Right":"Left"),
             position=[side*1.3,end*1.3,0.52]) {
            material("rubber", scale=[5.5, 5.5, 5.5], smooth=true) tire();
            material("steel") rotate([0,90,0]) difference() {
                cylinder(h=0.36,r=0.27,center=true);
                for (i=[0:4])
                    rotate([0,0,i*72]) translate([0.17,0,0])
                        cylinder(h=0.5,r=0.048,center=true,$fn=12);
            }
            collision("cylinder",axis="x") tire();
        }
}
