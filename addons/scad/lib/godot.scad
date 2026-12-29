// SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
// SPDX-License-Identifier: MPL-2.0
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

// SCAD Workshop. The plugin supplies this include automatically.
function _gd_path() = is_undef($gd_path) ? "" : $gd_path;
function _gd_mode() = is_undef($gd_mode) ? "preview" : $gd_mode;

module part(name, position=[0,0,0], rotation=[0,0,0], body="none",
            collision="none", mass=1, pivot=[0,0,0]) {
    p = str(_gd_path(), "/", name);
    if (_gd_mode()=="manifest")
        echo(["GD1","part",p,position,rotation,body,collision,mass,pivot]);
    if (_gd_mode()=="preview")
        translate(position+pivot) rotate(rotation) translate(-pivot)
            let($gd_path=p) children();
    else if (_gd_mode()=="mesh" && p==$gd_target)
        !let($gd_path=p,$gd_inside=true) children();
    else if (is_undef($gd_inside)) let($gd_path=p) children();
}

module material(name, scale=[1,1,1], rotation=[0,0,0], offset=[0,0,0], id="", smooth=false) {
    key = str(_gd_path(),"@",id=="" ? name : id);
    if (_gd_mode()=="manifest")
        echo(["GD1","material",_gd_path(),key,name,scale,rotation,offset,is_undef(smooth) ? false : smooth]);
    if (_gd_mode()=="preview" || (_gd_mode()=="mesh" && $gd_key==key))
        children();
}

module collision(shape="convex", id="", axis="z") {
    key = str(_gd_path(),"#",id=="" ? shape : id);
    if (_gd_mode()=="manifest")
        echo(["GD1","collision",_gd_path(),key,shape,axis]);
    if (_gd_mode()=="mesh" && $gd_key==key) children();
}

module marker(name, position=[0,0,0], rotation=[0,0,0]) {
    if (_gd_mode()=="manifest")
        echo(["GD1","marker",_gd_path(),name,position,rotation]);
}

module joint(name,type,a,b,position=[0,0,0],rotation=[0,0,0],exclude=true) {
    if (_gd_mode()=="manifest")
        echo(["GD1","joint",_gd_path(),name,type,a,b,position,rotation,exclude]);
}
