# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends VBoxContainer
const Compiler = preload("compiler.gd")
const Assembly = preload("assembly.gd")
const TEMPLATE = """// The workshop automatically includes godot.scad.
part("Crate", body="rigid", collision="box") {
    material("enamel", scale=[1,1,1], rotation=[0,0,0])
        cube([2,2,2], center=true);
    marker("Top", [0,0,1]);
}
"""
var code := preload("source.gd").new()
var preview := preload("preview.gd").new()
var title := Label.new()
var status := Label.new()
var dialog := EditorFileDialog.new()
var confirm := ConfirmationDialog.new()
var timer := Timer.new()
var live := CheckButton.new()
var path := ""
var dirty := false
var pending_path := ""
var thread := Thread.new()
var builder: Compiler
var generation := 0
var started := -1
var pending := false
var reset := true
var stopped := false
var original := ""
var units := 1.0

func _button(bar: HBoxContainer, label: String, action: Callable, hint := "") -> void:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.tooltip_text = hint
	b.pressed.connect(action)
	bar.add_child(b)

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	var bar := HBoxContainer.new()
	add_child(bar)
	_button(bar,"New",ask_open.bind(""))
	_button(bar,"Open…",_dialog.bind(false))
	_button(bar,"Save",save,"Ctrl+S")
	_button(bar,"Save as…",_dialog.bind(true))
	bar.add_child(VSeparator.new())
	_button(bar,"Definition",code.jump,"F12 · current file")
	_button(bar,"Build",build,"Ctrl+Enter · preview unsaved source")
	live.text = "Live"
	live.button_pressed = true
	bar.add_child(live)
	_button(bar,"Frame",preview.frame,"Orbit with left drag, pan with middle drag, wheel to zoom")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(title)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(split)
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	code.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_child(code)
	split.add_child(preview)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.max_lines_visible = 3
	status.text = "Open a .scad file or press Build to preview the starter model."
	add_child(status)
	dialog.access = EditorFileDialog.ACCESS_RESOURCES
	dialog.filters = PackedStringArray(["*.scad ; OpenSCAD"])
	dialog.file_selected.connect(_selected)
	add_child(dialog)
	confirm.dialog_text = "Discard unsaved SCAD changes?"
	confirm.confirmed.connect(func(): _load(pending_path))
	add_child(confirm)
	timer.one_shot = true
	timer.wait_time = 0.7
	timer.timeout.connect(build)
	add_child(timer)
	code.text_changed.connect(_changed)
	_load("")
	timer.stop()

func _dialog(saving: bool) -> void:
	dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE if saving else EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.current_file = path.get_file() if path!="" else "Model.scad"
	dialog.popup_file_dialog()

func _selected(file: String) -> void:
	if dialog.file_mode==EditorFileDialog.FILE_MODE_SAVE_FILE:
		save_to(file if file.ends_with(".scad") else file+".scad")
	else: ask_open(file)

func ask_open(file: String) -> void:
	if dirty:
		pending_path = file
		confirm.popup_centered()
	else: _load(file)

func _load(file: String) -> void:
	path = file
	code.file = path
	original = FileAccess.get_file_as_string(file) if file!="" else TEMPLATE
	code.text = original
	code.clear_undo_history()
	code.clear_error()
	dirty = false
	reset = true
	_options()
	_title()
	generation += 1
	if builder: builder.cancelled = true
	timer.start()
	if file!="": code.server.start()
	code.grab_focus.call_deferred()

func _options() -> void:
	var config := ConfigFile.new()
	if path!="" and FileAccess.file_exists(path+".import"): config.load(path+".import")
	units = config.get_value("params","metres_per_unit",1.0)
	code.directory = config.get_value("params","materials","res://materials")

func _title() -> void:
	title.text = ("* " if dirty else "")+(path if path!="" else "Untitled.scad")

func _changed() -> void:
	dirty = code.text!=original
	_title()
	generation += 1
	if builder: builder.cancelled = true
	pending = false
	if live.button_pressed: timer.start()

func save() -> void:
	if path=="": _dialog(true)
	else: save_to(path)

func save_to(file: String) -> void:
	if file==path and FileAccess.file_exists(file) and FileAccess.get_file_as_string(file)!=original:
		status.text = "File changed on disk. Use Save as to keep your edits."
		return
	var f := FileAccess.open(file,FileAccess.WRITE)
	if not f:
		status.text = "Could not save "+file
		return
	f.store_string(code.text)
	f.close()
	path = file
	code.file = file
	original = code.text
	dirty = false
	_title()
	code.server.start()
	var fs := EditorInterface.get_resource_filesystem()
	if not fs.is_scanning() and not fs.is_importing(): fs.scan()
	if started!=generation: build()

func build() -> void:
	timer.stop()
	if stopped: return
	if thread.is_started():
		pending = true
		return
	pending = false
	_options()
	started = generation
	status.text = "Building with OpenSCAD…"
	builder = Compiler.new()
	var file := path if path!="" else "res://Untitled.scad"
	var result := thread.start(builder.build.bind(file,code.text,units,ProjectSettings.get_setting("scad/executable","openscad")))
	if result!=OK: status.text = "Could not start preview worker"

func _process(_delta: float) -> void:
	if stopped or not thread.is_started() or thread.is_alive(): return
	var data: Dictionary = thread.wait_to_finish()
	if generation==started and not builder.cancelled:
		var assembly := Assembly.new()
		var obj := assembly.make(data,code.directory) if not data.is_empty() else null
		if obj:
			preview.show_model(obj,reset)
			reset = false
			code.clear_error()
			status.text = "%d parts  ·  %d mesh groups  ·  Drag to orbit, middle-drag to pan, scroll to zoom.  %s" % [assembly.nodes.size(),data.meshes.size(),builder.log_text+assembly.warnings]
		else:
			status.text = builder.error+assembly.error
			code.mark_error(status.text)
		status.tooltip_text = status.text
	if pending: build()

func _shortcut_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return
	if event.is_command_or_control_pressed() and event.keycode==KEY_S:
		save()
	elif event.is_command_or_control_pressed() and event.keycode==KEY_ENTER:
		build()
	elif event.keycode==KEY_F12: code.jump()
	else: return
	get_viewport().set_input_as_handled()

func shutdown() -> void:
	stopped = true
	code.server.stop()
	if builder: builder.cancelled = true
	if thread.is_started(): thread.wait_to_finish()
