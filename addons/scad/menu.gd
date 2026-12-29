# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends EditorContextMenuPlugin
signal requested(path: String)
func _popup_menu(paths: PackedStringArray) -> void:
	if paths.size()==1 and paths[0].get_extension()=="scad":
		add_context_menu_item("Edit in OpenSCAD workspace",func(_items): requested.emit(paths[0]))
