# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

extends Node3D
# A small arcade driving demo using the imported PackedScene as a physics body.
var rover: RigidBody3D
var turret: Node3D
var barrel: Node3D
var wheels: Array[Node3D] = []
var camera := Camera3D.new()
var camera_pitch := 0.38
var distance := 10.0
var mouse_captured := false
var start_transform := Transform3D.IDENTITY

const WHEEL_RADIUS := 0.52
const MAX_FORWARD_SPEED := 8.0
const MAX_REVERSE_SPEED := 4.0
const ACCELERATION := 20.0
const BRAKE_DECELERATION := 16.0
const REVERSE_ACCELERATION := 20.0
const COAST_DECELERATION := 1.5
const MAX_YAW_RATE := 1.4

func _ready() -> void:
	_set_mouse_captured(false)
	var scene := load("res://demo/Rover.scad") as PackedScene
	if not scene:
		push_error("Enable SCAD Workshop and reimport demo/Rover.scad.")
		return
	_make_environment()
	_make_ground()
	_make_speed_bump(0.0, -4.0, 0.12)
	_make_speed_bump(0.8, -7.0, 0.16)
	rover = scene.instantiate() as RigidBody3D
	rover.freeze = false
	rover.can_sleep = false
	# Keep the arcade rover upright while still letting it bounce over bumps.
	rover.axis_lock_angular_x = true
	rover.axis_lock_angular_z = true
	rover.linear_damp = 0.2
	rover.angular_damp = 0.8
	var friction := PhysicsMaterial.new()
	friction.friction = 0.15
	friction.bounce = 0.0
	rover.physics_material_override = friction
	rover.position = Vector3(0, 0.2, 0)
	add_child(rover)
	start_transform = rover.transform
	turret = rover.get_node("Turret") as Node3D
	barrel = turret.get_node("Cannon") as Node3D
	for wheel_name in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]:
		wheels.append(rover.get_node(wheel_name) as Node3D)
	add_child(camera)
	camera.fov = 40
	var text := Label.new()
	text.text = "SCAD WORKSHOP     /     ROVER 01\n\nW / S  accelerate · brake · reverse    A / D  steer\nLeft-click  capture mouse · Esc  release    Mouse  aim cannon\nScroll  zoom    R  reset"
	text.position = Vector2(24, 20)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("font_size", 16)
	add_child(text)

func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("141b26")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9e2ff")
	env.ambient_light_energy = 0.7
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -125, 0)
	rim.light_color = Color("87dbff")
	add_child(rim)

func _make_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(60, 0.2, 60)
	collision.shape = shape
	collision.position.y = -0.1
	ground.add_child(collision)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("364354")
	mesh.material_override = mat
	ground.add_child(mesh)
	add_child(ground)

func _make_speed_bump(x: float, z: float, radius: float) -> void:
	var bump := StaticBody3D.new()
	bump.name = "SpeedBump"
	# Bury half the cylinder: only a low, rounded obstacle remains above ground.
	bump.position = Vector3(x, 0, z)
	bump.rotation.z = PI / 2
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = 3.4
	cylinder.radial_segments = 48
	mesh.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b36b45")
	mesh.material_override = mat
	bump.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 3.4
	collision.shape = shape
	bump.add_child(collision)
	add_child(bump)

func _set_mouse_captured(captured: bool) -> void:
	mouse_captured = captured
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_set_mouse_captured(true)
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, 3)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance / 0.9, 30)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_set_mouse_captured(false)
		if event.keycode == KEY_R:
			_reset_rover()
	if event is InputEventMouseMotion and mouse_captured:
		if turret and barrel:
			turret.rotate_y(-event.relative.x * 0.003)
			barrel.rotation.x = clampf(barrel.rotation.x - event.relative.y * 0.003, -0.15, 1.1)

func _reset_rover() -> void:
	if not rover:
		return
	rover.freeze = true
	rover.global_transform = start_transform
	rover.linear_velocity = Vector3.ZERO
	rover.angular_velocity = Vector3.ZERO
	turret.rotation = Vector3.ZERO
	barrel.rotation = Vector3.ZERO
	rover.freeze = false

func _process(_delta: float) -> void:
	if not rover or not rover.is_inside_tree() or not turret:
		return
	var center := rover.global_position + Vector3(0, 1, 0)
	var turret_forward := -turret.global_transform.basis.z
	turret_forward.y = 0
	if turret_forward.length_squared() < 0.001:
		turret_forward = -rover.global_transform.basis.z
		turret_forward.y = 0
	if turret_forward.length_squared() < 0.001:
		turret_forward = Vector3.FORWARD
	turret_forward = turret_forward.normalized()
	# Stay behind the turret and look along its horizontal pointing direction.
	camera.global_position = center - turret_forward * distance * cos(camera_pitch)
	camera.global_position += Vector3.UP * distance * sin(camera_pitch)
	camera.look_at(center)

func _physics_process(delta: float) -> void:
	if not rover or not rover.is_inside_tree():
		return
	var forward := -rover.global_transform.basis.z
	forward.y = 0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var velocity := rover.linear_velocity
	var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)
	var speed := horizontal_velocity.dot(forward)
	var throttle := float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	var target_speed := speed
	if throttle > 0:
		if speed < -0.25:
			target_speed = move_toward(speed, 0, BRAKE_DECELERATION * delta)
		else:
			target_speed = move_toward(speed, MAX_FORWARD_SPEED, ACCELERATION * delta)
	elif throttle < 0:
		if speed > 0.25:
			target_speed = move_toward(speed, 0, BRAKE_DECELERATION * delta)
		else:
			target_speed = move_toward(speed, -MAX_REVERSE_SPEED, REVERSE_ACCELERATION * delta)
	else:
		target_speed = move_toward(speed, 0, COAST_DECELERATION * delta)

	# Apply a bounded force rather than assigning velocity, so the physics engine
	# can still resolve collisions with the ground and the speed bumps.
	var desired_velocity := forward * target_speed
	var correction := (desired_velocity - horizontal_velocity) * rover.mass / delta
	correction = correction.limit_length(rover.mass * BRAKE_DECELERATION)
	rover.apply_central_force(correction)

	var steer := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	var steering := clampf(absf(target_speed) / 2.0, 0.0, 1.0)
	var direction := signf(target_speed)
	rover.angular_velocity = Vector3(0, -steer * steering * MAX_YAW_RATE * direction, 0)
	for wheel in wheels:
		wheel.rotate_x(-speed / WHEEL_RADIUS * delta)
