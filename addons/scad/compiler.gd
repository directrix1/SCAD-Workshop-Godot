# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends RefCounted
# Runs with plain data only. No scene tree access on the preview worker.
var error := ""
var log_text := ""
var executable := "openscad"
var folder := ""
var cancelled := false
var unit := 1.0

func build(path: String, source: String, factor: float, binary: String) -> Dictionary:
	executable = binary if not binary.is_empty() else "openscad"
	unit = factor
	folder = OS.get_cache_dir().path_join("scad_%s_%s" % [OS.get_process_id(), get_instance_id()])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		error = "Cannot create temporary workspace."
		return {}
	var result := _compile(path, source)
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	return result

func _compile(path: String, source: String) -> Dictionary:
	var helper := ProjectSettings.globalize_path("res://addons/scad/lib/godot.scad")
	var base := ProjectSettings.globalize_path(path).get_base_dir()
	# Resolve relative includes for unsaved buffers compiled in a scratch directory.
	var re := RegEx.create_from_string(r"(?:include|use)\s*<([^>]+)>")
	var matches := re.search_all(source)
	matches.reverse()
	for m in matches:
		var rel: String = m.get_string(1)
		var full := base.path_join(rel).simplify_path()
		if rel == "godot.scad":
			full = helper
		if rel.is_relative_path() and FileAccess.file_exists(full):
			source = source.left(m.get_start(1)) + full + source.substr(m.get_end(1))
	# Imported STL and DXF references also need the original document directory.
	var imports := RegEx.create_from_string(r'(?:import|surface)\s*\(\s*(?:file\s*=\s*)?"([^"]+)"').search_all(source)
	imports.reverse()
	for m in imports:
		var rel: String = m.get_string(1)
		var full := base.path_join(rel).simplify_path()
		if rel.is_relative_path() and FileAccess.file_exists(full):
			source = source.left(m.get_start(1)) + full + source.substr(m.get_end(1))
	var f := FileAccess.open(folder+"/source.scad",FileAccess.WRITE)
	if not f:
		error = "Cannot write temporary SCAD source."
		return {}
	f.store_string(source)
	f.close()
	if not _run("manifest","", "info.echo"):
		return {}
	var records := []
	var jobs := {}
	var parts := {}
	for line in FileAccess.get_file_as_string(folder+"/info.echo").split("\n"):
		if not line.begins_with('ECHO: ["GD1"'):
			continue
		var row = JSON.parse_string(line.substr(6))
		if not row is Array or row.size() < 3:
			error = "Invalid SCAD metadata. Check names and numeric expressions. "+line
			return {}
		var sizes := {"part":9,"material":9,"collision":6,"marker":6,"joint":10}
		if not row[1] is String or not row[2] is String or sizes.get(row[1],0)!=row.size():
			error = "Unexpected GD1 record. "+line
			return {}
		if row[1] == "part":
			if parts.has(row[2]):
				error = "Duplicate part "+row[2]
				return {}
			parts[row[2]] = true
		if row[1] in ["material","collision"]:
			if jobs.has(row[3]):
				if jobs[row[3]] != row:
					error = "Different settings on %s. Assign distinct id values." % row[3]
					return {}
				continue
			jobs[row[3]] = row
		records.append(row)
	var plain := records.is_empty()
	if plain:
		records = [["GD1","material","","","default",[1,1,1],[0,0,0],[0,0,0],true]]
		jobs[""] = records[0]
	# With no material tags on a part, take its direct, untagged geometry.
	var tagged := {}
	for item in jobs.values():
		if item[1]=="material": tagged[item[2]]=true
	for part in parts:
		if not tagged.has(part):
			var key: String = part+"@default"
			jobs[key] = ["GD1","material",part,key,"default",[1,1,1],[0,0,0],[0,0,0],true]
	var meshes := {}
	for key in jobs:
		var implicit: bool = jobs[key][1]=="material" and parts.has(jobs[key][2]) and not tagged.has(jobs[key][2])
		if not _run("mesh",key,"part.stl",jobs[key][2]):
			if (implicit or plain) and "empty" in error.to_lower():
				# A new or empty document imports as an empty scene.
				if plain: records.clear()
				error = ""
				continue
			error = str(key)+"  "+error
			return {}
		if implicit: records.append(jobs[key])
		var vertices := _read_stl()
		if vertices.is_empty():
			error = "Empty or invalid binary STL for "+str(key)
			return {}
		meshes[key] = vertices
	return {"records":records,"meshes":meshes,"unit":unit,"name":path.get_file().get_basename().validate_node_name()}

func _run(mode: String, key: String, file: String, target := "") -> bool:
	if cancelled:
		return false
	var out := []
	var dest := folder+"/"+file
	if FileAccess.file_exists(dest): DirAccess.remove_absolute(dest)
	var f := FileAccess.open(folder+"/run.scad",FileAccess.WRITE)
	if not f:
		error = "Cannot write OpenSCAD wrapper."
		return false
	f.store_string('include <%s>\n$gd_mode="%s"; $gd_key=%s; $gd_target=%s;\ninclude <source.scad>\n' % [ProjectSettings.globalize_path("res://addons/scad/lib/godot.scad"),mode,JSON.stringify(key),JSON.stringify(target)])
	f.close()
	var args := PackedStringArray(["-o",dest])
	if mode == "mesh":
		args.append_array(["--export-format","binstl"])
	args.append(folder+"/run.scad")
	var status := OS.execute(executable,args,out,true)
	var msg := "".join(out)
	if mode == "manifest" and FileAccess.file_exists(dest):
		msg += FileAccess.get_file_as_string(dest)
	for line in msg.split("\n"):
		if line.contains("ERROR:") or line.contains("Parser error"):
			error = line
			return false
		if line.contains("WARNING:") and not log_text.contains(line):
			log_text += line+"\n"
	if status != 0 or not FileAccess.file_exists(dest):
		error = "OpenSCAD exited %s. Check the executable and geometry. %s" % [status,msg.right(700)]
		return false
	return true

func _read_stl() -> PackedVector3Array:
	var f := FileAccess.open(folder+"/part.stl",FileAccess.READ)
	if not f or f.get_length() < 84:
		return []
	f.seek(80)
	var count := f.get_32()
	if count*50+84 != f.get_length():
		return []
	var v := PackedVector3Array()
	v.resize(3*count)
	for i in count:
		f.seek(96+50*i)
		for j in [0,2,1]:
			var x := f.get_float()
			var y := f.get_float()
			var z := f.get_float()
			v[3*i+j] = Vector3(x,z,-y)*unit
	return v
