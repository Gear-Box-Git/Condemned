shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap;
// Spruce boughs. COLOR.r is a tint pick, COLOR.g how far it sways, COLOR.b light inside
// the crown. The snow is on top; underneath there is only shade.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.9 + dot(w.xz, vec2(0.31, 0.23));
	VERTEX.xz += vec2(sin(t), cos(t * 0.81)) * 0.05 * COLOR.g * COLOR.b;
}

void fragment() {
	vec4 bough = texture(albedo_tex, UV);
	float lod = textureQueryLod(albedo_tex, UV).x;
	ALPHA = bough.a * (1.0 + max(lod, 0.0) * 0.3);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 col = bough.rgb * mix(vec3(0.86, 0.94, 0.90), vec3(1.05, 1.0, 0.86), COLOR.r) * mix(0.5, 1.0, COLOR.b);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		float white = smoothstep(0.35, 0.7, min(col.r, col.b));
		col = mix(col * 0.6, vec3(0.03, 0.045, 0.03), white);
	}
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	AO = COLOR.b;
}
