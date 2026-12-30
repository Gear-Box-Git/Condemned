shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint = vec3(1.0, 0.05, 0.02);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - smoothstep(0.05, 0.09, UV.x);
	float stripes = smoothstep(0.45, 0.5, abs(fract((world.x + world.z) * 0.22 - TIME * 0.6) - 0.5) * 2.0);
	float pulse = 0.65 + 0.35 * sin(TIME * 12.0);
	ALBEDO = tint * 1.6;
	ALPHA = clamp(edge * 0.95 + stripes * 0.42 * pulse + 0.14, 0.0, 0.95);
}
