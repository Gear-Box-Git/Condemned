shader_type spatial;
render_mode world_vertex_coords;
// Flying lumps of snow, the same way as bricks: a pure function of `clock`. Each instance sits at its resting place;
// INSTANCE_CUSTOM.xyz is where it starts from, relative to that, and .w is when.
// COLOR.r seeds the spin, COLOR.g is the flight time, COLOR.b lightens.

uniform float clock = -1.0;
uniform float gravity = 16.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D data_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying float light;

vec3 spin(vec3 v, vec3 axis, float a) {
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	vec3 rest = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - rest;
	float flight = max(COLOR.g, 0.01);
	float k = clamp((clock - INSTANCE_CUSTOM.w) / flight, 0.0, 1.0);
	float left = 1.0 - k;
	vec3 axis = normalize(vec3(sin(COLOR.r * 91.0), cos(COLOR.r * 57.0), sin(COLOR.r * 23.0 + 1.0)) + 0.001);
	float a = left * (4.0 + 9.0 * COLOR.r);
	local = spin(local, axis, a);
	NORMAL = spin(NORMAL, axis, a);
	TANGENT = spin(TANGENT, axis, a);
	BINORMAL = spin(BINORMAL, axis, a);
	vec3 path = INSTANCE_CUSTOM.xyz * left;
	path.y += 0.5 * gravity * flight * flight * k * left;
	VERTEX = clock < INSTANCE_CUSTOM.w ? rest - vec3(0.0, 50.0, 0.0) : rest + local + path;
	light = COLOR.b;
}

void fragment() {
	float grain = texture(data_tex, UV * 0.7).r;
	ALBEDO = mix(vec3(0.55, 0.66, 0.82), vec3(0.84, 0.87, 0.92), grain) * (0.88 + 0.16 * light);
	NORMAL_MAP = texture(normal_tex, UV * 0.5).xyz;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.05, 0.07, 0.10);
}
