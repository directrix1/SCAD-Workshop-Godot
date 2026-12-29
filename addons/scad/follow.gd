# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

extends CollisionShape3D
# Only attached when an articulated part shares an ancestor body.
@export var source_part: NodePath
@export var local_shape: Transform3D
@onready var target := get_node_or_null(source_part) as Node3D

func _ready() -> void:
	process_physics_priority = 100
	set_physics_process(target != null)

func _physics_process(_delta: float) -> void:
	var pose := (get_parent() as Node3D).global_transform.affine_inverse()*target.global_transform*local_shape
	if not transform.is_equal_approx(pose):
		transform = pose
