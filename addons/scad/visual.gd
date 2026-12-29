# SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
# SPDX-License-Identifier: MPL-2.0
#
# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

@tool
extends MeshInstance3D
# Persist uniforms even when imported on a headless build machine.
@export var mapping_scale := Vector3.ONE
@export var mapping_rotation := Vector3.ZERO
@export var mapping_offset := Vector3.ZERO

func _enter_tree() -> void:
	set_instance_shader_parameter("texture_scale",mapping_scale)
	set_instance_shader_parameter("texture_rotation",mapping_rotation)
	set_instance_shader_parameter("texture_offset",mapping_offset)
