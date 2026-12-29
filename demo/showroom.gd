# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

extends Node3D
# A scene using the imported PackedScene exactly as game code would.
var rover: RigidBody3D
var camera := Camera3D.new()
var yaw := 0.68
var pitch := 0.40
var distance := 10.0
var elapsed := 0.0
var automatic := true

func _ready() -> void:
	var scene := load("res://demo/Rover.scad") as PackedScene
	if not scene:
		push_error("Enable SCAD Workshop and reimport demo/Rover.scad.")
		return
	rover = scene.instantiate()
	rover.freeze = true
	add_child(rover)
	add_child(camera)
	camera.fov = 40
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("141b26")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9e2ff")
	env.ambient_light_energy = 0.7
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,35,0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20,-125,0)
	rim.light_color = Color("87dbff")
	add_child(rim)
	var floor_mesh := MeshInstance3D.new()
	var plate := CylinderMesh.new()
	plate.top_radius = 4.1
	plate.bottom_radius = 4.2
	plate.height = 0.15
	floor_mesh.mesh = plate
	floor_mesh.position.y = -0.076
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("364354")
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var text := Label.new()
	text.text = "SCAD WORKSHOP     /     ROVER 01\n\nDrag to orbit    ·    Scroll to zoom    ·    Space toggles autoplay\nArrow keys aim    ·    W / S spin the wheels    ·    F8 stops"
	text.position = Vector2(24,20)
	text.add_theme_font_size_override("font_size",16)
	add_child(text)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x*0.01
		pitch = clampf(pitch+event.relative.y*0.01,0.08,1.48)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: distance = maxf(distance*0.9,3)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: distance = minf(distance/0.9,30)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_SPACE: automatic = not automatic
		if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_W,KEY_S]: automatic = false

func _process(_delta: float) -> void:
	var center := Vector3(0,1,0)
	camera.position = center+distance*Vector3(cos(pitch)*sin(yaw),sin(pitch),cos(pitch)*cos(yaw))
	camera.look_at(center)

func _physics_process(delta: float) -> void:
	if not rover: return
	elapsed += delta
	var turret := rover.get_node("Turret") as Node3D
	var barrel := turret.get_node("Cannon") as Node3D
	var wheel_speed := float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	if automatic:
		turret.rotation.y = sin(elapsed*0.65)*0.85
		barrel.rotation.x = 0.22+sin(elapsed*0.9)*0.19
		wheel_speed = -0.6
	else:
		turret.rotate_y(delta*Input.get_axis("ui_right","ui_left"))
		barrel.rotation.x = clampf(barrel.rotation.x+delta*Input.get_axis("ui_down","ui_up"),-0.12,0.95)
	for wheel in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
		rover.get_node(wheel).rotate_x(3.0*wheel_speed*delta)
