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

func compile(source: String, angle := 40.0, file := "res://demo/Fixture.scad") -> Node3D:
	var compiler := preload("res://addons/scad/compiler.gd").new()
	var assembly := preload("res://addons/scad/assembly.gd").new()
	var data := compiler.build(file,source,1.0,ProjectSettings.get_setting("scad/executable","openscad"))
	var model := assembly.make(data,file,angle) if data else null
	if not model:
		push_error(compiler.error+assembly.error)
	return model

func normals(model: Node3D, visual: String, array := Mesh.ARRAY_NORMAL) -> PackedVector3Array:
	return (model.get_node(visual) as MeshInstance3D).mesh.surface_get_arrays(0)[array]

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
	var demo := (load("res://demo/HeadBotDemo.tscn") as PackedScene).instantiate()
	root.add_child(demo)
	await create_timer(0.5).timeout
	check(demo.jaw.rotation.x>0.01 and demo.eyes.all(func(e): return not e.quaternion.is_equal_approx(Quaternion.IDENTITY)),"HeadBot demo moves jaw and eyes")
	demo.free()
	var model := compile('part("Gate"){part("Post",body="static") cube(1);part("Door",body="rigid",pivot=[1,0,0],collision="box") cube([2,2,1]);joint("Hinge","hinge","/Gate/Post","/Gate/Door",[1,0,0]);}')
	if model:
		check(model.get_node("Hinge") is HingeJoint3D and model.get_node("Hinge").node_b==NodePath("../Door"),"Joint paths")
		check(model.get_node("Door").position==Vector3.RIGHT,"Custom pivot")
		model.free()
	else: failures += 1
	var paint := 'part("Paint"){material("copper") cube(1);material("steel") translate([2,0,0]) cube(1);}'
	model = compile(paint)
	if model:
		check(["copper","steel"].all(func(m): return model.get_node("Visual_"+m).material_override.resource_path=="res://demo/materials/%s.tres"%m),"Materials beside the model")
		model.free()
	else: failures += 1
	model = compile(paint,40.0,"res://Fixture.scad")
	check(model!=null and model.get_node("Visual_copper").material_override.resource_path!="res://demo/materials/copper.tres","Other folders' materials stay local")
	if model: model.free()
	var shapes := 'part("Shading"){material("default",id="box") cube(1);material("default",id="flat",smooth=false) C;material("default",id="auto") C;material("default",id="on",smooth=true) C;material("default",id="undefined",smooth=undef) C;material("default",id="all",smooth=180) C;}'.replace("C","cylinder(r=1,h=1,$fn=32)")
	var shading := compile(shapes)
	if shading:
		var auto := normals(shading,"Visual_auto")
		var points := normals(shading,"Visual_auto",Mesh.ARRAY_VERTEX)
		check(Array(normals(shading,"Visual_box")).all(func(n): return absf(n.x)+absf(n.y)+absf(n.z)>0.999),"Auto smoothing keeps box edges sharp")
		check(Array(auto).all(func(n): return absf(n.y)>0.999 or absf(n.y)<0.001),"Auto smoothing keeps cylinder caps flat")
		check(range(auto.size()).all(func(i): return absf(auto[i].y)>0.999 or auto[i].dot(Vector3(points[i].x,0,points[i].z).normalized())>0.9999),"Auto smoothing gives radial side normals")
		check(auto!=normals(shading,"Visual_flat"),"smooth=false gives flat shading")
		check(auto==normals(shading,"Visual_on") and auto==normals(shading,"Visual_undefined"),"Auto smoothing is the default")
		check(Array(normals(shading,"Visual_all")).any(func(n): return absf(n.y)>0.01 and absf(n.y)<0.99),"smooth=180 blends every face")
		shading.free()
	else: failures += 1
	shading = compile(shapes,0.0)
	if shading:
		check(normals(shading,"Visual_auto")==normals(shading,"Visual_flat"),"Smooth angle import option")
		shading.free()
	else: failures += 1
	var empty := compile("")
	check(empty!=null and empty.get_child_count()==0,"Empty document imports as an empty scene")
	if empty: empty.free()
	for shape in ["box","convex","capsule","cylinder","sphere","trimesh","decompose"]:
		model = compile('part("Body",body="static",collision="%s") cube([1,2,3]);'%shape)
		check(model!=null and model.find_children("*","CollisionShape3D",false,false).size()>0,shape)
		if model: model.free()
	quit(1 if failures else 0)
