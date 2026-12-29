// SPDX-FileCopyrightText: 2026 Edward Flick <directrix1@gmail.com>
// SPDX-License-Identifier: MPL-2.0
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

shader_type spatial;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metallic : hint_range(0,1) = 0.0;
uniform float roughness : hint_range(0,1) = 0.65;
uniform float normal_strength : hint_range(0,2) = 0.0;
uniform float sharpness : hint_range(1,32) = 5.0;
instance uniform vec3 texture_scale = vec3(1.0);
instance uniform vec3 texture_rotation = vec3(0.0);
instance uniform vec3 texture_offset = vec3(0.0);
varying vec3 p;
varying vec3 n;
varying mat3 to_view;
void vertex() {
	vec3 a = radians(texture_rotation);
	vec3 c = cos(a), s = sin(a);
	mat3 rx = mat3(vec3(1,0,0),vec3(0,c.x,s.x),vec3(0,-s.x,c.x));
	mat3 ry = mat3(vec3(c.y,0,-s.y),vec3(0,1,0),vec3(s.y,0,c.y));
	mat3 rz = mat3(vec3(c.z,s.z,0),vec3(-s.z,c.z,0),vec3(0,0,1));
	mat3 project_axes = transpose(rz*ry*rx)*mat3(vec3(1,0,0),vec3(0,0,1),vec3(0,-1,0));
	p = (project_axes*VERTEX)*texture_scale+texture_offset;
	n = project_axes*NORMAL;
	to_view = MODELVIEW_NORMAL_MATRIX*transpose(project_axes);
}
vec3 sample_tri(sampler2D tex, vec3 w, vec3 uv) {
	return texture(tex,uv.yz).rgb*w.x + texture(tex,uv.zx).rgb*w.y + texture(tex,uv.xy).rgb*w.z;
}
void fragment() {
	vec3 w = pow(abs(normalize(n)),vec3(sharpness));
	w /= max(dot(w,vec3(1)),0.00000001);
	ALBEDO = tint.rgb * sample_tri(albedo_texture,w,p);
	vec3 orm = sample_tri(orm_texture,w,p);
	AO = orm.r;
	ROUGHNESS = roughness*orm.g;
	METALLIC = metallic*orm.b;
	if (normal_strength>0.0) {
		vec2 x = texture(normal_texture,p.yz).rg*2.0-1.0;
		vec2 y = texture(normal_texture,p.zx).rg*2.0-1.0;
		vec2 z = texture(normal_texture,p.xy).rg*2.0-1.0;
		vec3 d = vec3(0,x)*w.x+vec3(y.y,0,y.x)*w.y+vec3(z,0)*w.z;
		NORMAL = normalize(to_view*(n+normal_strength*(d-n*dot(n,d))));
	}
}
