shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap;
// Leaf sprays. Normals point out from the crown so it shades as one soft mass.
// COLOR.r is a tint pick, COLOR.g how far it sways, COLOR.b shade inside the crown.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 young : source_color = vec3(0.92, 1.0, 0.84);
uniform vec3 dry : source_color = vec3(1.0, 0.90, 0.66);
uniform float cut = 0.42;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + dot(w.xz, vec2(0.35, 0.21));
	VERTEX.xz += vec2(sin(t), cos(t * 0.83)) * 0.045 * COLOR.g;
	VERTEX.y += sin(t * 2.1 + w.y) * 0.02 * COLOR.g;
}

void fragment() {
	vec4 leaf = texture(albedo_tex, UV);
	// Keep far trees full: mip levels thin out the cut.
	float lod = textureQueryLod(albedo_tex, UV).x;
	ALPHA = leaf.a * (1.0 + max(lod, 0.0) * 0.28);
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALBEDO = leaf.rgb * mix(young, dry, COLOR.r) * mix(0.42, 1.0, COLOR.b);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	AO = COLOR.b;
	BACKLIGHT = vec3(0.20, 0.22, 0.07) * COLOR.b;
}
