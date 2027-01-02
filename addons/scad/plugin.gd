# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends EditorPlugin
const Workspace = preload("workspace.gd")
var screen: Workspace
var importer := preload("importer.gd").new()
var menu := preload("menu.gd").new()
var creator := preload("menu.gd").new()
var views: Array[Control] = []

func _enter_tree() -> void:
	for key in ["scad/executable","scad/language_server"]:
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key,"openscad" if key=="scad/executable" else "")
		ProjectSettings.add_property_info({"name":key,"type":TYPE_STRING,"hint":PROPERTY_HINT_GLOBAL_FILE})
	add_import_plugin(importer)
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_scanning(): fs.filesystem_changed.connect(_reimport_stale,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	else: _reimport_stale.call_deferred()
	if not _has_main_screen(): return
	screen = Workspace.new()
	screen.hide()
	EditorInterface.get_editor_main_screen().add_child(screen)
	menu.requested.connect(_open)
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM,menu)
	creator.creating = true
	creator.create.connect(screen.ask_create)
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM_CREATE,creator)
	# The FileSystem dock opens imported scenes itself. Its views emit gui_input before
	# handling activation, so accepting the event there routes .scad files here instead.
	var dock := EditorInterface.get_file_system_dock()
	for view in dock.find_children("*","Tree",true,false)+dock.find_children("*","ItemList",true,false):
		view.gui_input.connect(_activate.bind(view))
		views.append(view)

func _open(path: String) -> void:
	EditorInterface.set_main_screen_editor("OpenSCAD")
	screen.ask_open(path)

# Godot trusts its filesystem cache, so assets built by an older importer version need an explicit reimport.
func _reimport_stale() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_importing(): return
	var stale := PackedStringArray()
	var dirs := [fs.get_filesystem()]
	while dirs:
		var dir: EditorFileSystemDirectory = dirs.pop_back()
		for i in dir.get_subdir_count(): dirs.append(dir.get_subdir(i))
		for i in dir.get_file_count():
			var path := dir.get_file_path(i)
			var config := ConfigFile.new()
			if path.get_extension()=="scad" and config.load(path+".import")==OK and config.get_value("remap","importer","")==importer._get_importer_name() and config.get_value("remap","importer_version",0)<importer._get_format_version():
				stale.append(path)
	if stale: fs.reimport_files(stale)

func _activate(event: InputEvent, view: Control) -> void:
	var file = null
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		if view is Tree:
			var item: TreeItem = view.get_item_at_position(event.position)
			if item: file = item.get_metadata(0)
		else:
			var index: int = view.get_item_at_position(event.position,true)
			if index>=0: file = view.get_item_metadata(index)
	elif event.is_action_pressed("ui_accept"):
		if view is Tree:
			if view.get_selected(): file = view.get_selected().get_metadata(0)
		elif view.get_selected_items().size()==1:
			file = view.get_item_metadata(view.get_selected_items()[0])
	if file is String and file.get_extension()=="scad":
		view.accept_event()
		_open(file)

func _exit_tree() -> void:
	remove_import_plugin(importer)
	var fs := EditorInterface.get_resource_filesystem()
	if fs.filesystem_changed.is_connected(_reimport_stale): fs.filesystem_changed.disconnect(_reimport_stale)
	if screen:
		remove_context_menu_plugin(menu)
		remove_context_menu_plugin(creator)
		for view in views:
			if is_instance_valid(view) and view.gui_input.is_connected(_activate.bind(view)): view.gui_input.disconnect(_activate.bind(view))
		screen.shutdown()
		screen.queue_free()

func _has_main_screen() -> bool:
	return DisplayServer.get_name() != "headless"
func _get_plugin_name() -> String:
	return "OpenSCAD"
func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("CSGPolygon3D","EditorIcons")
func _make_visible(on: bool) -> void:
	if screen: screen.visible = on
func _get_unsaved_status(for_scene: String) -> String:
	if screen and screen.dirty and for_scene.is_empty(): return "OpenSCAD has unsaved changes."
	return ""
func _save_external_data() -> void:
	if screen and screen.dirty and not screen.path.is_empty(): screen.save_to(screen.path)
