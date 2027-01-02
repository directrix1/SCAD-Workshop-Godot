# SPDX-FileCopyrightText: 2027 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

extends Node3D
# HeadBot drifts around, chatters, and follows the mouse cursor with its eyes.
# Any imported model with Jaw, EyeLeft and EyeRight parts facing Godot's model front works here.
const EYE_RANGE := 0.5
const JAW_OPEN := 0.42
var bot: Node3D
var jaw: Node3D
var antenna: Node3D
var eyes: Array[Node3D] = []
var camera := Camera3D.new()
var wander_time := 0.0
var talk_time := 0.0
var wandering := true
var talking := true
var wobble := Vector2.ZERO
var wobble_speed := Vector2.ZERO

func _ready() -> void:
	var scene := load("res://demo/HeadBot.scad") as PackedScene
	if not scene:
		push_error("Enable SCAD Workshop and reimport demo/HeadBot.scad.")
		return
	_make_environment()
	bot = scene.instantiate() as Node3D
	add_child(bot)
	jaw = bot.get_node("Jaw") as Node3D
	antenna = bot.get_node_or_null("Antenna") as Node3D
	for eye_name in ["EyeLeft", "EyeRight"]:
		eyes.append(bot.get_node(eye_name) as Node3D)
	camera.fov = 40
	camera.position = Vector3(0, 1.7, 5.2)
	add_child(camera)
	camera.look_at(Vector3(0, 0.05, -0.6))
	var text := Label.new()
	text.text = "SCAD WORKSHOP     /     HEADBOT\n\nMouse  HeadBot watches the cursor\nSpace  pause wandering    T  toggle talking"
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
	env.ambient_light_energy = 0.6
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -150, 0)
	rim.light_color = Color("87dbff")
	rim.light_energy = 0.8
	add_child(rim)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	ground.mesh = plane
	ground.position.y = -1.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("364354")
	ground.material_override = mat
	add_child(ground)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			wandering = not wandering
		if event.keycode == KEY_T:
			talking = not talking

func _process(delta: float) -> void:
	if not bot:
		return
	# A looping path in front of the camera, with its velocity and acceleration.
	var t := wander_time
	var velocity := Vector3.ZERO
	var acceleration := Vector3.ZERO
	if wandering:
		wander_time += delta
		velocity = Vector3(0.65 * cos(t * 0.43), 0.28 * cos(t * 1.1), 0.26 * cos(t * 0.29))
		acceleration = Vector3(-0.28 * sin(t * 0.43), -0.3 * sin(t * 1.1), -0.075 * sin(t * 0.29))
	bot.position = Vector3(1.5 * sin(t * 0.43), 0.25 * sin(t * 1.1), -0.9 + 0.9 * sin(t * 0.29))
	# Turn towards the direction of travel, bank into it and nod with climbs.
	var lean := Vector3(-velocity.y * 0.4, velocity.x * 0.35, -velocity.x * 0.15)
	bot.rotation = bot.rotation.lerp(lean, 1.0 - exp(-4.0 * delta))

	# Talk in phrases of irregular syllables.
	var open := 0.0
	if talking:
		talk_time += delta
		var phrase := clampf(sin(talk_time * 0.8) * 3.0 + 1.0, 0.0, 1.0)
		open = JAW_OPEN * phrase * absf(sin(talk_time * 7.0 + sin(talk_time * 2.3) * 1.7))
	var jaw_before := jaw.rotation.x
	jaw.rotation.x = lerpf(jaw.rotation.x, open, 1.0 - exp(-25.0 * delta))

	# Aim both eyes at a point along the cursor ray, limited to a natural range.
	var depth := camera.global_position.distance_to(bot.global_position) * 0.55
	var target := bot.to_local(camera.project_position(get_viewport().get_mouse_position(), depth))
	for eye in eyes:
		var direction := (target - eye.position).normalized()
		var angle := direction.angle_to(Vector3.MODEL_FRONT)
		if angle > EYE_RANGE:
			direction = Vector3.MODEL_FRONT.slerp(direction, EYE_RANGE / angle)
		var look := Basis.looking_at(direction, Vector3.UP, true).get_rotation_quaternion()
		eye.quaternion = eye.quaternion.slerp(look, 1.0 - exp(-18.0 * delta))

	# The antenna lags behind accelerations and jaw snaps on a damped spring.
	if antenna and delta > 0:
		var push := bot.global_basis.inverse() * acceleration
		var drive := Vector2(-push.z * 10.0 - (jaw.rotation.x - jaw_before) / delta * 0.5, push.x * 10.0)
		wobble_speed += (drive - wobble * 60.0 - wobble_speed * 3.0) * delta
		wobble += wobble_speed * delta
		antenna.rotation = Vector3(wobble.x, 0, wobble.y)
