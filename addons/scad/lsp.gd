# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends RefCounted
# Optional stdio client. Native completions remain available without it.
signal completed(items: Array)
var process := {}
var bytes := PackedByteArray()
var ready := false
var uri := ""
var revision := 0
var latest := 1
var previous := ""

func start() -> void:
	var exe: String = ProjectSettings.get_setting("scad/language_server","")
	if exe=="" or not process.is_empty(): return
	process = OS.execute_with_pipe(exe,["--stdio"],false)
	if process.is_empty():
		push_warning("Cannot start OpenSCAD language server")
		return
	send("initialize",{"processId":OS.get_process_id(),"rootUri":_uri("res://"),"capabilities":{"textDocument":{"completion":{"completionItem":{"snippetSupport":false}}}}},1)

func _uri(path: String) -> String:
	var absolute := ProjectSettings.globalize_path(path)
	return "file://"+("" if absolute.begins_with("/") else "/")+absolute.uri_encode().replace("%2F","/").replace("%3A",":")

func send(method: String, params: Dictionary, id := 0) -> void:
	var packet := {"jsonrpc":"2.0","method":method,"params":params}
	if id!=0: packet.id = id
	var s := JSON.stringify(packet)
	process.stdio.store_string("Content-Length: %d\r\n\r\n%s" % [s.to_utf8_buffer().size(),s])

func request(path: String, code: CodeEdit) -> void:
	if not ready or path.is_empty(): return
	var next := _uri(path)
	revision += 1
	if next!=uri:
		if uri!="": send("textDocument/didClose",{"textDocument":{"uri":uri}})
		uri = next
		send("textDocument/didOpen",{"textDocument":{"uri":uri,"languageId":"openscad","version":revision,"text":code.text}})
	elif code.text!=previous:
		send("textDocument/didChange",{"textDocument":{"uri":uri,"version":revision},"contentChanges":[{"text":code.text}]})
	previous = code.text
	latest += 1
	var line := code.get_caret_line()
	var col := code.get_line(line).left(code.get_caret_column()).to_utf16_buffer().size() >> 1
	send("textDocument/completion",{"textDocument":{"uri":uri},"position":{"line":line,"character":col}},latest)

func poll() -> void:
	if process.is_empty(): return
	if not OS.is_process_running(process.pid):
		process.clear()
		ready = false
		return
	process.stderr.get_buffer(4096)
	var incoming: PackedByteArray = process.stdio.get_buffer(65536)
	if incoming.is_empty(): return
	bytes.append_array(incoming)
	while bytes.size()>0:
		var header := bytes.slice(0,mini(1024,bytes.size())).get_string_from_ascii()
		var end := header.find("\r\n\r\n")
		if end<0: return
		var count := header.left(end).to_lower().get_slice("content-length:",1).strip_edges().to_int()
		if count<=0:
			stop()
			return
		if bytes.size()<end+4+count: return
		var msg = JSON.parse_string(bytes.slice(end+4,end+4+count).get_string_from_utf8())
		bytes = bytes.slice(end+4+count)
		if not msg is Dictionary or not msg.has("result"): continue
		if msg.get("id")==1:
			send("initialized",{})
			ready = true
		elif msg.get("id")==latest:
			var items = msg.result
			if items is Dictionary: items = items.get("items",[])
			if items is Array: completed.emit(items)

func stop() -> void:
	if not process.is_empty() and OS.is_process_running(process.pid):
		OS.kill(process.pid)
	process.clear()
	ready = false
