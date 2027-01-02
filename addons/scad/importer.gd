# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends EditorImportPlugin
const Compiler = preload("compiler.gd")
const Assembly = preload("assembly.gd")

func _get_importer_name() -> String:
	return "workshop.openscad"
func _get_visible_name() -> String:
	return "OpenSCAD scene"
func _get_recognized_extensions() -> PackedStringArray:
	return ["scad"]
func _get_save_extension() -> String:
	return "scn"
func _get_resource_type() -> String:
	return "PackedScene"
func _get_preset_count() -> int:
	return 1
func _get_preset_name(_i: int) -> String:
	return "Scene"
func _get_priority() -> float:
	return 1.0
func _get_import_order() -> int:
	return 100
# Bump when imported scenes change so existing assets reimport.
func _get_format_version() -> int:
	return 2
# Collision shapes read meshes back from the RenderingServer, which deadlocks on import worker threads.
func _can_import_threaded() -> bool:
	return false
func _get_import_options(_path: String, _preset: int) -> Array[Dictionary]:
	return [{"name":"metres_per_unit","default_value":1.0,"property_hint":PROPERTY_HINT_RANGE,"hint_string":"0.000001,100,0.000001,or_greater"},{"name":"smooth_angle","default_value":Assembly.SMOOTH_ANGLE,"property_hint":PROPERTY_HINT_RANGE,"hint_string":"0,180,0.1,degrees"}]
func _get_option_visibility(_path: String, _name: StringName, _options: Dictionary) -> bool:
	return true
func _import(path: String, dest: String, options: Dictionary, _variants: Array[String], _files: Array[String]) -> Error:
	var builder := Compiler.new()
	var data := builder.build(path,FileAccess.get_file_as_string(path),options.metres_per_unit,ProjectSettings.get_setting("scad/executable","openscad"))
	if data.is_empty():
		push_error(path+"  "+builder.error)
		return ERR_PARSE_ERROR
	var assembly := Assembly.new()
	var model := assembly.make(data,path,options.get("smooth_angle",Assembly.SMOOTH_ANGLE))
	if not model:
		push_error(path+"  "+assembly.error)
		return ERR_INVALID_DATA
	if builder.log_text+assembly.warnings!="":
		push_warning(path+"  "+builder.log_text+assembly.warnings)
	var scene := PackedScene.new()
	var status := scene.pack(model)
	model.free()
	if status!=OK: return status
	return ResourceSaver.save(scene,dest+".scn")
