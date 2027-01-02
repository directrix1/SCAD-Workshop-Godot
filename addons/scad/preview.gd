# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends SubViewportContainer
var view := SubViewport.new()
var camera := Camera3D.new()
var gizmo := preload("gizmo.gd").new()
var target := Vector3.ZERO
var radius := 4.0
var yaw := 0.66
var pitch := 0.42
var model: Node3D
var bounds := AABB()
var seen := false

func _ready() -> void:
	stretch = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	view.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("212b39")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e6f1ff")
	env.ambient_light_energy = 0.66
	camera.environment = env
	camera.fov = 42
	for angles in [Vector3(-48,-35,0),Vector3(-26,155,0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = angles
		sun.light_energy = 1.6 if angles.y<0 else 0.65
		view.add_child(sun)
	gizmo.camera = camera
	gizmo.picked.connect(view_from)
	add_child(gizmo)
	resized.connect(_camera)

func show_model(obj: Node3D, reset: bool) -> void:
	if model: model.free()
	model = obj
	for n in [obj]+obj.find_children("*","Node3D",true,false):
		if n is RigidBody3D: n.freeze = true
		if n is CollisionShape3D: n.disabled = true
		if n is Joint3D:
			n.node_a = NodePath()
			n.node_b = NodePath()
	view.add_child(obj)
	if reset: frame()

func frame() -> void:
	if not model: return
	seen = false
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var box: AABB = mesh.global_transform*mesh.get_aabb()
		bounds = bounds.merge(box) if seen else box
		seen = true
	if seen:
		target = bounds.get_center()
		radius = maxf(0.001,bounds.size.length()*1.6*maxf(1.0,size.y/maxf(1,size.x)))
	_camera()

# Look from a Godot-space direction. Picking the current view flips to the opposite side.
func view_from(direction: Vector3) -> void:
	if camera.basis.z.dot(direction)>0.9999: direction = -direction
	pitch = asin(clampf(direction.y,-1,1))
	yaw = atan2(direction.x,direction.z) if absf(direction.y)<0.9999 else 0.0
	_camera()

func _camera() -> void:
	camera.near = radius/1000
	camera.far = radius*100
	camera.basis = Basis.from_euler(Vector3(-pitch,yaw,0))
	camera.position = target+camera.basis.z*radius
	gizmo.position = Vector2(size.x-gizmo.size.x-8*EditorInterface.get_editor_scale(),8*EditorInterface.get_editor_scale())
	gizmo.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: radius *= 0.88
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: radius /= 0.88
		radius = clampf(radius,0.001,1000000)
		if event.double_click: frame()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			yaw -= event.relative.x*0.009
			pitch = clampf(pitch+event.relative.y*0.009,-PI/2,PI/2)
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			target += camera.basis*Vector3(-event.relative.x,event.relative.y,0)*radius/maxf(size.y,1)
	_camera()
