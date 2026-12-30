shader_type spatial;
// Curtained window with a lamp on behind it. UV is in metres.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 warm : source_color = vec3(1.0, 0.74, 0.44);
uniform float energy = 1.5;

void fragment() {
	float fold = 0.5 + 0.5 * sin(UV.x * 34.0 + 3.0 * texture(grime_tex, UV * 0.3).r);
	float pool = texture(grime_tex, UV * 0.11 + 0.4).a;
	ALBEDO = vec3(0.35, 0.28, 0.2);
	EMISSION = warm * energy * mix(0.62, 1.0, fold) * (0.7 + 0.6 * pool);
	ROUGHNESS = 0.25;
}
