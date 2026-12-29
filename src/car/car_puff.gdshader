shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
// One particle of smoke or flame, facing the camera, torn at the edges by noise.

uniform sampler2D grunge : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.7);
uniform float opacity = 0.3;
uniform bool flame = false;

varying float age;
varying float pick;
varying flat vec3 up_view;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	pick = fract(float(INSTANCE_ID) * 0.618);
	float a = flame ? sin(float(INSTANCE_ID) * 2.4) * 0.25 : INSTANCE_CUSTOM.x + float(INSTANCE_ID) * 1.7;
	mat4 face = INV_VIEW_MATRIX;
	face[3] = MODEL_MATRIX[3];
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	VERTEX = vec3(q * size, 0.0);
	up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.35));
	NORMAL = up_view;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 at = UV * 0.32 + vec2(pick * 3.1, pick * 7.7);
	if (flame) {
		at.y += age * 0.35;
		float n = texture(grunge, at).b * 0.6 + texture(grunge, at * 2.3).b * 0.4;
		p.x *= 1.0 + smoothstep(0.2, -1.0, p.y) * 1.3; // narrow towards the tip
		float body = 1.0 - length(p * vec2(1.15, 0.95));
		float heat = body * 1.5 + (n - 0.5) * 1.5 - age * 0.95;
		float a = smoothstep(0.05, 0.4, heat);
		vec3 hot = mix(vec3(0.85, 0.07, 0.01), vec3(1.0, 0.33, 0.04), smoothstep(0.1, 0.55, heat));
		hot = mix(hot, vec3(1.0, 0.78, 0.35), smoothstep(0.75, 1.3, heat));
		ALBEDO = vec3(0.0);
		EMISSION = hot * mix(0.9, 1.7, smoothstep(0.2, 1.0, heat));
		ALPHA = a * COLOR.a * 0.9;
	} else {
		float n = texture(grunge, at).b * 0.65 + texture(grunge, at * 2.1).b * 0.35;
		float body = clamp(1.0 - length(p), 0.0, 1.0);
		float a = smoothstep(0.0, 0.9, body * 1.25 + (n - 0.6) * 0.8);
		ALBEDO = tint * mix(0.8, 1.15, n);
		ALPHA = a * opacity * COLOR.a;
		NORMAL = up_view;
	}
}
