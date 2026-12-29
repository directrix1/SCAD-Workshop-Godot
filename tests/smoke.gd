# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

extends SceneTree
# Run from the example project after importing. Exit 1 on any failed check.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS  ", label)

func _init() -> void:
	run.call_deferred()

func compile(source: String) -> Node3D:
	var compiler := preload("res://addons/scad/compiler.gd").new()
	var assembly := preload("res://addons/scad/assembly.gd").new()
	var data := compiler.build("res://demo/Fixture.scad",source,1.0,ProjectSettings.get_setting("scad/executable","openscad"))
	var model := assembly.make(data,"res://materials") if data else null
	if not model:
		push_error(compiler.error+assembly.error)
	return model

func normals(model: Node3D, visual: String) -> PackedVector3Array:
	return (model.get_node(visual) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]

func run() -> void:
	var scene := load("res://demo/Rover.scad") as PackedScene
	check(scene!=null,"Imported PackedScene")
	if not scene:
		quit(1)
		return
	var rover := scene.instantiate() as RigidBody3D
	rover.freeze = true
	root.add_child(rover)
	var cannon := rover.get_node("Turret/Cannon") as Node3D
	check(cannon.get_node("Muzzle") is Marker3D,"Nested marker")
	check(rover.find_children("*","CollisionShape3D",false,false).size()==7,"Seven direct collision shapes")
	check(cannon.get_node("Visual_steel").mapping_rotation==Vector3(90,0,0),"Per-instance material rotation")
	check(cannon.get_node("Visual_steel").material_override==rover.get_node("Turret/Visual_steel").material_override,"Shared material")
	rover.get_node("Turret").rotation.y = PI/2
	cannon.rotation.x = 0.2
	await physics_frame
	await physics_frame
	check(rover.get_node("Cannon_Collision").global_position.is_equal_approx(cannon.to_global(Vector3(0,0,-1.2))),"Animated collider")
	rover.free()
	var model := compile('part("Gate"){part("Post",body="static") cube(1);part("Door",body="rigid",pivot=[1,0,0],collision="box") cube([2,2,1]);joint("Hinge","hinge","/Gate/Post","/Gate/Door",[1,0,0]);}')
	if model:
		check(model.get_node("Hinge") is HingeJoint3D and model.get_node("Hinge").node_b==NodePath("../Door"),"Joint paths")
		check(model.get_node("Door").position==Vector3.RIGHT,"Custom pivot")
		model.free()
	else: failures += 1
	var shading := compile('part("Shading"){material("default",id="default") cube(1);material("default",id="flat",smooth=false) cube(1);material("default",id="smooth",smooth=true) cube(1);material("default",id="undefined",smooth=undef) cube(1);}')
	if shading:
		var default_normals := normals(shading,"Visual_default")
		var flat_normals := normals(shading,"Visual_flat")
		var smooth_normals := normals(shading,"Visual_smooth")
		var undefined_normals := normals(shading,"Visual_undefined")
		check(default_normals==flat_normals,"Material flat shading is the default")
		check(smooth_normals!=flat_normals,"Material smooth shading")
		check(undefined_normals==flat_normals,"Undefined smooth uses flat shading")
		shading.free()
	else: failures += 1
	for shape in ["box","convex","capsule","cylinder","sphere","trimesh","decompose"]:
		model = compile('part("Body",body="static",collision="%s") cube([1,2,3]);'%shape)
		check(model!=null and model.find_children("*","CollisionShape3D",false,false).size()>0,shape)
		if model: model.free()
	quit(1 if failures else 0)
