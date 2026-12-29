shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

void fragment() {
	bool wall = UV.y > 1.0;
	float strip = pow(clamp(UV.y, 0.0, 1.0), 4.0);
	float rise = clamp(UV.y - 1.0, 0.0, 1.0);
	float flicker = 0.9 + 0.1 * sin(TIME * 23.0 + UV.x * 17.0);
	float a = wall ? pow(1.0 - rise, 2.5) * 0.7 : strip * 0.9 + 0.05;
	ALBEDO = vec3(2.2, 0.10, 0.04) * a * flicker;
	ALPHA = 1.0;
}
