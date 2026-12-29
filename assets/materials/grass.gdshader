shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Dry tufts. COLOR is the blade colour, UV.y how far up the blade.

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.7 + dot(w.xz, vec2(0.5, 0.3));
	VERTEX.xz += vec2(sin(t), cos(t * 0.8)) * 0.035 * UV.y * UV.y;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = COLOR.rgb * 0.5;
}
