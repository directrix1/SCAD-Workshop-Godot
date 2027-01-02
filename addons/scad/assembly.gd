# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends RefCounted
const FOLLOW = preload("follow.gd")
const TRI = preload("triplanar.gdshader")
const BODIES = {"none":"Node3D","static":"StaticBody3D","rigid":"RigidBody3D","character":"CharacterBody3D","animatable":"AnimatableBody3D","area":"Area3D","vehicle":"VehicleBody3D","wheel":"VehicleWheel3D"}
const JOINTS = {"hinge":"HingeJoint3D","pin":"PinJoint3D","slider":"SliderJoint3D","cone_twist":"ConeTwistJoint3D","6dof":"Generic6DOFJoint3D"}
const SMOOTH_ANGLE := 40.0
var error := ""
var smooth_angle := SMOOTH_ANGLE
var warnings := ""
var root: Node3D
var nodes := {}
var pivots := {"":Vector3.ZERO}
var materials := {}
var unit := 1.0
var material_dirs := PackedStringArray()

# Material search order: the model's own materials folder, then the project's.
static func find_dirs(file: String) -> PackedStringArray:
	var dirs := PackedStringArray()
	for dir in [(file.get_base_dir() if file!="" else "res://").path_join("materials"),"res://materials"]:
		dir = dir.simplify_path()
		if dir not in dirs: dirs.append(dir)
	return dirs

func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _pos(a: Array) -> Vector3:
	return Vector3(a[0],a[2],-a[1])*unit

func _basis(a: Array) -> Basis:
	return Basis(Vector3.UP,deg_to_rad(a[2]))*Basis(Vector3.FORWARD,deg_to_rad(a[1]))*Basis(Vector3.RIGHT,deg_to_rad(a[0]))

func _add(parent: Node, child: Node, label: String) -> void:
	child.name = label.validate_node_name()
	parent.add_child(child,true)
	child.owner = root

func make(data: Dictionary, file: String, angle := SMOOTH_ANGLE) -> Node3D:
	unit = data.unit
	material_dirs = find_dirs(file)
	smooth_angle = angle
	var records: Array = data.records
	var top := 0
	for r in records:
		if r[1]=="part" and r[2].count("/")==1 or r[2]=="":
			top += 1
		for a in r:
			if a is Array and (a.size()!=3 or not a.all(func(x): return x is float or x is int)):
				error = "Expected a numeric three-vector in "+str(r)
				return null
	if top != 1 or records.is_empty() or records[0][1]!="part":
		root = Node3D.new()
		root.name = data.name
		nodes[""] = root
	var visuals := {}
	var kinds := {}
	var jobs := []
	var links := []
	for r in records:
		var path: String = r[2]
		if r[1]=="part":
			var parent_path := path.left(path.rfind("/"))
			var label := path.get_file()
			if not BODIES.has(r[5]) or label=="" or label.validate_node_name()!=label or ("@" in label or "#" in label) or (parent_path!="" and not nodes.has(parent_path)):
				error = "Invalid body, parent or name for "+path
				break
			var n := ClassDB.instantiate(BODIES[r[5]]) as Node3D
			if root==null:
				root = n
				root.name = label
			else:
				_add(nodes[parent_path],n,label)
			if n is RigidBody3D:
				n.mass = r[7]
			pivots[path] = _pos(r[8])
			n.transform = Transform3D(_basis(r[4]),_pos(r[3])+pivots[path]-pivots[parent_path])
			nodes[path] = n
			kinds[path] = r[6]
			continue
		var part: Node3D = nodes[path]
		if r[1]=="marker":
			var marker := Marker3D.new()
			_add(part,marker,r[3])
			marker.transform = Transform3D(_basis(r[5]),_pos(r[4])-pivots[path])
		elif r[1]=="joint":
			links.append(r)
		else:
			var points: PackedVector3Array = data.meshes[r[3]]
			if pivots[path]!=Vector3.ZERO:
				for i in points.size():
					points[i] -= pivots[path]
			if r[1]=="collision":
				jobs.append([path,r[4],points,r[5]])
			else:
				var crease := _crease(r[8])
				if not error.is_empty(): break
				var mi := MeshInstance3D.new()
				_add(part,mi,"Visual_"+r[3].get_slice("@",1))
				mi.mesh = _mesh(points,crease)
				_assign(mi,r)
				if not visuals.has(path):
					visuals[path] = PackedVector3Array()
				visuals[path].append_array(points)
	for path in kinds:
		if kinds[path]=="custom" and not jobs.any(func(j): return j[0]==path):
			error = "Missing collision() geometry for "+path
		elif not kinds[path] in ["none","custom"]:
			if not visuals.has(path):
				error = "No material() geometry for collision on "+path
			else:
				jobs.append([path,kinds[path],visuals[path],"z"])
	for job in jobs:
		if error.is_empty():
			_collision(nodes[job[0]],job[1],job[2],job[3])
	for r in links:
		if not error.is_empty():
			break
		if not JOINTS.has(r[4]) or not nodes.get(r[5]) is PhysicsBody3D or (r[6]!="" and not nodes.get(r[6]) is PhysicsBody3D):
			error = "Check joint type and absolute body paths on "+r[3]
			break
		var j := ClassDB.instantiate(JOINTS[r[4]]) as Joint3D
		_add(nodes[r[2]],j,r[3])
		j.transform = Transform3D(_basis(r[8]),_pos(r[7])-pivots[r[2]])
		j.node_a = j.get_path_to(nodes[r[5]])
		if r[6]!="":
			j.node_b = j.get_path_to(nodes[r[6]])
		j.exclude_nodes_from_collision = r[9]
	if not error.is_empty():
		if root: root.free()
		return null
	return root

func _crease(smooth) -> float:
	if smooth is bool: return smooth_angle if smooth else 0.0
	if smooth is float or smooth is int: return clampf(smooth,0,180)
	error = "Expected smooth=true, false or a crease angle in degrees, got "+str(smooth)
	return 0.0

# Corner normals average the angle-weighted normals of faces at the same position
# that lie within the crease angle, so curved facets blend while hard edges stay sharp.
func _mesh(points: PackedVector3Array, angle := 0.0) -> ArrayMesh:
	var faces := PackedVector3Array()
	faces.resize(floori(points.size()/3.0))
	for t in faces.size():
		var a := points[3*t]
		faces[t] = (a-points[3*t+2]).cross(a-points[3*t+1]).normalized()
	var normals := PackedVector3Array()
	normals.resize(points.size())
	if angle<=0:
		for t in faces.size():
			for k in 3: normals[3*t+k] = faces[t]
	else:
		var limit := cos(deg_to_rad(angle))-0.00001
		var groups := {}
		for t in faces.size():
			for k in 3:
				var p := points[3*t+k]
				if not groups.has(p): groups[p] = []
				groups[p].append_array([t,(points[3*t+(k+1)%3]-p).angle_to(points[3*t+(k+2)%3]-p)])
		for t in faces.size():
			for k in 3:
				var group: Array = groups[points[3*t+k]]
				var sum := Vector3.ZERO
				for g in range(0,group.size(),2):
					var n := faces[group[g]]
					if faces[t].dot(n)>=limit: sum += n*group[g+1]
				normals[3*t+k] = sum.normalized() if sum.length_squared()>0 else faces[t]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	return st.commit()

func _assign(mi: MeshInstance3D, r: Array) -> void:
	var key: String = r[4]
	if not materials.has(key):
		var mat: Material
		for dir in material_dirs:
			var path: String = dir.path_join(key+".tres")
			if ResourceLoader.exists(path):
				mat = load(path) as Material
				if mat: break
		if not mat:
			mat = ShaderMaterial.new()
			mat.shader = TRI
			mat.resource_name = key
			if key!="default": warnings += "Missing material "+key+".tres. Using white.\n"
		materials[key] = mat
	mi.material_override = materials[key]
	mi.set_meta("scad_material",key)
	if mi.material_override is ShaderMaterial:
		mi.set_script(preload("visual.gd"))
		mi.set("mapping_scale",_v(r[5]))
		mi.set("mapping_rotation",_v(r[6]))
		mi.set("mapping_offset",_v(r[7]))
		for i in 3:
			mi.set_instance_shader_parameter(["texture_scale","texture_rotation","texture_offset"][i],_v(r[i+5]))
	elif mi.material_override is BaseMaterial3D:
		var mat := mi.material_override.duplicate() as BaseMaterial3D
		mat.uv1_triplanar = true
		var s := _v(r[5])
		mat.uv1_scale = Vector3(s.x,s.z,s.y)
		mat.uv1_offset = _pos(r[7])/unit
		mi.material_override = mat
		if _v(r[6])!=Vector3.ZERO: warnings += key+" needs the supplied shader for rotation.\n"

func _collision(part: Node3D, kind: String, points: PackedVector3Array, axis: String) -> void:
	var body := part
	var pose := Transform3D.IDENTITY
	while body and not body is CollisionObject3D:
		pose = body.transform * pose
		body = body.get_parent() as Node3D
	if not body:
		body = StaticBody3D.new()
		_add(part,body,"StaticCollision")
		pose = Transform3D.IDENTITY
		part = body
	var box := AABB(points[0],Vector3.ZERO)
	for p in points: box = box.expand(p)
	var t := Transform3D(Basis.IDENTITY,box.get_center())
	var shapes := []
	match kind:
		"box":
			var shape := BoxShape3D.new()
			shape.size = box.size
			shapes.append(shape)
		"sphere":
			var shape := SphereShape3D.new()
			var radius := 0.0
			for p in points: radius = maxf(radius,p.distance_to(t.origin))
			shape.radius = radius
			shapes.append(shape)
		"capsule","cylinder":
			if not axis in ["x","y","z"]:
				error = "Expected cylinder or capsule axis x, y or z"
				return
			if axis=="x": t.basis = Basis(Vector3.BACK,-PI/2)
			if axis=="y": t.basis = Basis(Vector3.RIGHT,-PI/2)
			var height := 0.0
			var radius := 0.0
			for p in points:
				var q: Vector3 = t.affine_inverse()*p
				height = maxf(height,2*absf(q.y))
				radius = maxf(radius,Vector2(q.x,q.z).length())
			var shape = CapsuleShape3D.new() if kind=="capsule" else CylinderShape3D.new()
			shape.height = maxf(height,2*radius) if kind=="capsule" else height
			shape.radius = radius
			shapes.append(shape)
		"convex","trimesh","decompose":
			t = Transform3D.IDENTITY
			var mesh := _mesh(points)
			if kind=="trimesh":
				if not body is StaticBody3D or body is AnimatableBody3D:
					error = "trimesh needs a static body"
					return
				shapes.append(mesh.create_trimesh_shape())
			elif kind=="convex":
				shapes.append(mesh.create_convex_shape())
			else:
				var temp := MeshInstance3D.new()
				temp.mesh = mesh
				temp.create_multiple_convex_collisions()
				for owner in temp.get_children():
					for c in owner.get_children():
						if c is CollisionShape3D: shapes.append(c.shape)
				temp.free()
		_:
			error = "Unknown collision type "+kind
			return
	if shapes.is_empty() or shapes.has(null):
		error = "Failed generating "+kind+" for "+str(part.name)
		return
	for shape in shapes:
		var c := CollisionShape3D.new()
		c.shape = shape
		_add(body,c,str(part.name)+"_Collision")
		c.transform = pose*t
		if part!=body:
			c.set_script(FOLLOW)
			c.set("source_part",c.get_path_to(part))
			c.set("local_shape",t)
