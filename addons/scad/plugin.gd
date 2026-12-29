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

func _enter_tree() -> void:
	for key in ["scad/executable","scad/language_server"]:
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key,"openscad" if key=="scad/executable" else "")
		ProjectSettings.add_property_info({"name":key,"type":TYPE_STRING,"hint":PROPERTY_HINT_GLOBAL_FILE})
	add_import_plugin(importer)
	if not _has_main_screen(): return
	screen = Workspace.new()
	screen.hide()
	EditorInterface.get_editor_main_screen().add_child(screen)
	menu.requested.connect(_open)
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM,menu)

func _open(path: String) -> void:
	EditorInterface.set_main_screen_editor("OpenSCAD")
	screen.ask_open(path)

func _exit_tree() -> void:
	remove_import_plugin(importer)
	if screen:
		remove_context_menu_plugin(menu)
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
