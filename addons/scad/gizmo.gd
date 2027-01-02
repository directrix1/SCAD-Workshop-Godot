# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends Control
# View axis widget labelled in SCAD axes. Click an axis to look from that side.
signal picked(direction: Vector3)
const AXES = [Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]
const VIEWS = ["Right","Back","Top","Left","Front","Bottom"]
var camera: Camera3D
var hovered := -1
var pressed_at := Vector2.INF
var dot := 8.0

func _ready() -> void:
	var ui := EditorInterface.get_editor_scale()
	dot = 8*ui
	custom_minimum_size = Vector2(80,80)*ui
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_PASS
	mouse_exited.connect(_hover.bind(Vector2.INF))
	tooltip_text = "Click an axis to view from that side, again for the opposite side. Drag to orbit."

# Axis ids 0-2 are +X +Y +Z, 3-5 the negatives, sorted back to front.
func _axes() -> Array:
	var list := []
	if not camera: return list
	var inverse := camera.global_basis.inverse()
	var center := size/2
	var reach := size.x/2-dot-2
	for i in 3:
		var d: Vector3 = inverse*AXES[i]
		var offset := Vector2(d.x,-d.y)*reach
		list.append([i,center+offset,d.z])
		list.append([i+3,center-offset,-d.z])
	list.sort_custom(func(a,b): return a[2]<b[2])
	return list

func _draw() -> void:
	if hovered>=0 or pressed_at!=Vector2.INF:
		draw_circle(size/2,size.x/2,Color(0.5,0.5,0.5,0.25),true,-1,true)
	var theme := EditorInterface.get_editor_theme()
	var font := theme.get_font("rotation_control","EditorFonts")
	var font_size := theme.get_font_size("rotation_control_size","EditorFonts")
	for a in _axes():
		var axis: int = a[0]%3
		var base := theme.get_color(["axis_x_color","axis_y_color","axis_z_color"][axis],"Editor")
		var c := Color(base.lightened(0.75),1) if a[0]==hovered else Color(base,clampf(remap((a[2]+1)/2,0,0.5,0.35,1),0,1))
		draw_circle(a[1],dot,c,true,-1,true)
		if a[0]<3:
			var along: Vector2 = a[1]-size/2
			draw_line(size/2,size/2+along.limit_length(maxf(along.length()-dot,0)),c,1.5,true)
			var letter: String = "XYZ"[axis]
			draw_string(font,a[1]+Vector2(-dot,font.get_height(font_size)*0.25),letter,HORIZONTAL_ALIGNMENT_CENTER,2*dot,font_size,Color(0,0,0,c.a*0.6))
		else:
			draw_circle(a[1],dot*0.8,c.darkened(0.4),true,-1,true)

func _get_tooltip(at: Vector2) -> String:
	var i := _axis_at(at)
	return "%s view (%s%s)" % [VIEWS[i],"+" if i<3 else "-","XYZ"[i%3]] if i>=0 else tooltip_text

func _axis_at(at: Vector2) -> int:
	var found := -1
	for a in _axes():
		if at.distance_to(a[1])<=dot: found = a[0]
	return found

func _hover(at: Vector2) -> void:
	var next := _axis_at(at)
	if next!=hovered:
		hovered = next
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask==0:
		_hover(event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		# Drags pass through to the preview, which orbits.
		if event.pressed and event.position.distance_to(size/2)<=size.x/2:
			pressed_at = event.position
			accept_event()
		elif not event.pressed and pressed_at!=Vector2.INF:
			var axis := _axis_at(event.position) if event.position.distance_to(pressed_at)<4 else -1
			pressed_at = Vector2.INF
			if axis>=0: picked.emit(AXES[axis%3]*(1 if axis<3 else -1))
			hovered = -2
			_hover(event.position)
			accept_event()
		queue_redraw()
