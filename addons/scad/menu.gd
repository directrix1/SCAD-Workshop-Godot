# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends EditorContextMenuPlugin
signal requested(path: String)
signal create(kind: String, folder: String)
var creating := false

func _get_menu_options(data: Dictionary) -> void:
	var theme := EditorInterface.get_editor_theme()
	if creating:
		var prefix := "New " if data.get("needs_prefix",false) else ""
		add_context_menu_item(prefix+"OpenSCAD Model...",func(d): create.emit("scad",d.get("base_directory","res://")),theme.get_icon("CSGPolygon3D","EditorIcons"))
		add_context_menu_item(prefix+"SCAD Material...",func(d): create.emit("tres",d.get("base_directory","res://")),theme.get_icon("ShaderMaterial","EditorIcons"))
		return
	var files: PackedStringArray = data.get("selected_files",PackedStringArray())
	if files.size()==1 and files[0].get_extension()=="scad":
		add_context_menu_item("Edit in OpenSCAD workspace",func(_d): requested.emit(files[0]))
