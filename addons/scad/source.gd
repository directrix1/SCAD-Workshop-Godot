# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends CodeEdit
const Assembly = preload("assembly.gd")
const HINTS = {
	"part":"name, position, rotation, body, collision, mass, pivot",
	"material":"name, scale, rotation, offset, id, smooth",
	"collision":"shape, id, axis","marker":"name, position, rotation",
	"joint":"name, type, a, b, position, rotation, exclude",
	"cube":"size, center","cylinder":"h, r1, r2, center, r, d, d1, d2",
	"sphere":"r, d","circle":"r, d","square":"size, center","polygon":"points, paths, convexity",
	"polyhedron":"points, faces, convexity","translate":"v","rotate":"a, v","scale":"v",
	"mirror":"v","multmatrix":"m","resize":"newsize, auto","color":"c, alpha",
	"linear_extrude":"height, center, convexity, twist, slices, scale","rotate_extrude":"angle, convexity",
	"offset":"r, delta, chamfer","projection":"cut","import":"file, convexity","surface":"file, center, invert",
	"text":"text, size, font, halign, valign, spacing","render":"convexity","children":"index",
	"assert":"condition, message","lookup":"key, table","cross":"a, b","norm":"v","len":"v","rands":"min, max, count, seed"
}
const WORDS = "module function if else for intersection_for let each include use true false undef echo union intersection difference hull minkowski concat str chr ord search abs acos asin atan atan2 ceil cos exp floor ln log max min pow round sign sin sqrt tan is_undef is_bool is_num is_string is_list is_function version version_num parent_module PI $fn $fa $fs $t $preview $children"
const KEYWORDS = ["module","function","include","use","true","false","undef","PI"]
const FLOW = ["if","else","for","intersection_for","let","each"]
const WORKSHOP = ["part","material","marker","collision","joint"]
const SHAPES = ["none","custom","box","sphere","capsule","cylinder","convex","decompose","trimesh"]
var file := ""
var directory := "res://materials"
var server := preload("lsp.gd").new()
var definitions := {}
var signatures := {}
var options := {}
var last_query := ""
var highlighted := -1

func _ready() -> void:
	gutters_draw_line_numbers = true
	gutters_draw_fold_gutter = true
	code_completion_enabled = true
	code_completion_prefixes = ['"',"$","="]
	auto_brace_completion_enabled = true
	set_auto_indent_enabled(true)
	indent_use_spaces = true
	context_menu_enabled = true
	add_comment_delimiter("//","",true)
	add_comment_delimiter("/*","*/",false)
	_theme()
	EditorInterface.get_editor_settings().settings_changed.connect(_theme)
	text_changed.connect(_changed)
	server.completed.connect(_extra)

# Follow the editor's text theme so every token stays readable on its background.
func _color(key: String, fallback := "text_color") -> Color:
	var settings := EditorInterface.get_editor_settings()
	var name := "text_editor/theme/highlighting/"+key
	return settings.get_setting(name if settings.has_setting(name) else "text_editor/theme/highlighting/"+fallback)

func _theme() -> void:
	var high := CodeHighlighter.new()
	high.number_color = _color("number_color")
	high.symbol_color = _color("symbol_color")
	high.function_color = _color("function_color")
	high.member_variable_color = _color("member_variable_color")
	for word in WORDS.split(" "): high.add_keyword_color(word,_color("gdscript/global_function_color","function_color"))
	for word in HINTS: high.add_keyword_color(word,_color("gdscript/global_function_color","function_color"))
	for word in KEYWORDS: high.add_keyword_color(word,_color("keyword_color"))
	for word in FLOW: high.add_keyword_color(word,_color("control_flow_keyword_color","keyword_color"))
	for word in WORKSHOP: high.add_keyword_color(word,_color("gdscript/annotation_color","engine_type_color"))
	high.add_color_region("//","",_color("comment_color"),true)
	high.add_color_region("/*","*/",_color("comment_color"))
	high.add_color_region('"','"',_color("string_color"))
	syntax_highlighter = high
	if highlighted>=0: set_line_background_color(highlighted,_color("mark_color"))

func _process(_delta: float) -> void:
	server.poll()

func _index() -> void:
	definitions.clear()
	signatures = HINTS.duplicate()
	var re := RegEx.create_from_string(r"^\s*(?:(?:module|function)\s+(\w+)\s*\(([^)]*)\)|([\w$]+)\s*=(?!=))")
	for i in get_line_count():
		var m := re.search(get_line(i))
		if m:
			if m.get_string(1)!="":
				signatures[m.get_string(1)] = m.get_string(2)
				definitions[m.get_string(1)] = i
			else: definitions[m.get_string(3)] = i

func _prefix() -> String:
	return get_line(get_caret_line()).left(get_caret_column())

func _changed() -> void:
	clear_error()
	var s := _prefix()
	var name := _function(s)
	set_code_hint(name+"("+signatures.get(name,HINTS.get(name,""))+")" if name!="" and (signatures.has(name) or HINTS.has(name)) else "")
	if s!="" and (s.right(1).is_valid_identifier() or s.right(1) in ['"','$','=']):
		request_code_completion.call_deferred(true)

func _function(s: String) -> String:
	var m := RegEx.create_from_string(r"(\w+)\s*\([^()]*$").search(s)
	return m.get_string(1) if m else ""

func _request_code_completion(_force: bool) -> void:
	_index()
	last_query = _prefix()
	options.clear()
	var name := _function(last_query)
	var quoted := last_query.count('"')%2==1
	if quoted:
		var values := []
		var before := last_query.left(last_query.rfind('"')).replace(" ","")
		if before.ends_with("body="): values = Assembly.BODIES.keys()
		elif before.ends_with("axis="): values = ["x","y","z"]
		elif before.ends_with("collision="): values = SHAPES
		elif name=="collision": values = SHAPES.slice(2)
		elif name=="joint": values = Assembly.JOINTS.keys()
		elif name=="material":
			for folder in [directory,"res://addons/scad/materials"]:
				if DirAccess.dir_exists_absolute(folder):
					for f in DirAccess.get_files_at(folder):
						if f.ends_with(".tres"): values.append(f.get_basename())
		for v in values: options[v] = v
	else:
		for word in WORDS.split(" "): options[word] = word
		for word in definitions: options[word] = word
		for word in signatures: options[word] = word
		if signatures.has(name):
			for param in signatures[name].split(","):
				var label: String = param.strip_edges().get_slice("=",0)+"="
				options[label] = label
		server.request(file,self)
	_show_options()

func _extra(items: Array) -> void:
	if last_query!=_prefix() or not has_focus(): return
	for item in items:
		if item is Dictionary and item.has("label"):
			options[item.label] = item.label
	_show_options()

func _show_options() -> void:
	for word in options:
		add_code_completion_option(CodeEdit.KIND_PLAIN_TEXT,word,options[word])
	update_code_completion_options(true)

func jump() -> void:
	_index()
	var word := ""
	var col := get_caret_column()
	for token in RegEx.create_from_string(r"[a-zA-Z_$][a-zA-Z0-9_$]*").search_all(get_line(get_caret_line())):
		if token.get_start()<=col and token.get_end()>=col:
			word = token.get_string()
			break
	if definitions.has(word):
		set_caret_line(definitions[word])
		center_viewport_to_caret()

func clear_error() -> void:
	if highlighted>=0 and highlighted<get_line_count(): set_line_background_color(highlighted,Color.TRANSPARENT)
	highlighted = -1

func mark_error(msg: String) -> void:
	clear_error()
	var m := RegEx.create_from_string(r"source\.scad,? line (\d+)").search(msg)
	if m:
		highlighted = clampi(m.get_string(1).to_int()-1,0,get_line_count()-1)
		set_line_background_color(highlighted,_color("mark_color"))
