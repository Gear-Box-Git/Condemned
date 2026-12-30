shader_type spatial;
render_mode cull_disabled;
// Water that runs along the road behind the player. UV is metres: x across, y along.

#include "foam.gdshaderinc"

uniform float front = 0.0;
// 1 while it runs, down to 0 as it drains away.
uniform float depth = 1.0;
uniform vec3 mud : source_color = vec3(0.36, 0.315, 0.225);
uniform vec3 mud_dark : source_color = vec3(0.25, 0.22, 0.155);
uniform vec3 foam_colour : source_color = vec3(0.80, 0.78, 0.70);

varying float behind;
varying float crest;

// How far the edge of the water is ahead of or behind the middle.
float ragged(float across) {
	return 2.6 * smooth_noise(vec2(across * 0.5, TIME * 1.7)) - across * across * 0.035;
}

float height(float across, float along) {
	float off = front + ragged(across) - along;
	float body = 0.75 * smoothstep(0.0, 5.0, off);
	float roll = exp(-pow(max(abs(off - 2.6), 0.001) / 2.0, 2.0));
	float lumps = 0.7 + 0.45 * smooth_noise(vec2(across * 0.6, along * 0.3 + TIME * 2.0));
	lumps += 0.22 * smooth_noise(vec2(across * 1.9 + 5.0, along * 0.9 - TIME * 4.0));
	float swell = 0.12 * sin(along * 0.8 - TIME * 5.0 + across * 0.4) * smoothstep(3.0, 9.0, off);
	return (body + 2.3 * roll * lumps + swell) * depth;
}

void vertex() {
	float h = height(UV.x, UV.y);
	float dx = height(UV.x + 0.4, UV.y) - h;
	float dy = height(UV.x, UV.y + 0.4) - h;
	behind = front + ragged(UV.x) - UV.y;
	crest = smoothstep(7.5, 1.0, behind);
	// The ribbon's tangent points across the road and its binormal along it, either way round.
	vec3 across = normalize(TANGENT);
	vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), across));
	NORMAL = normalize(vec3(0.0, 0.4, 0.0) - across * dx - along * dy);
	VERTEX.y += h - 0.3 * (1.0 - depth) - 0.06;
}

void fragment() {
	if (behind < 0.0 || depth < 0.02) {
		discard;
	}
	vec2 p = vec2(UV.x, UV.y - TIME * 9.0);
	float drawn = lace(p * 1.7) * (0.35 + 0.65 * smooth_noise(p * 0.25));
	float torn = smooth_noise(p * vec2(2.4, 1.6)) * 0.6 + smooth_noise(p * 6.3) * 0.4;
	// The face of the wave tears into streaks that run down it.
	float streak = smooth_noise(vec2(UV.x * 2.6, behind * 0.7 - TIME * 3.0)) * 0.45;
	streak += smooth_noise(vec2(UV.x * 7.0, behind * 2.2 - TIME * 6.0)) * 0.33;
	streak += smooth_noise(vec2(UV.x * 17.0, behind * 7.0 - TIME * 9.0)) * 0.22;
	float foam = max(drawn * 0.5, crest * smoothstep(0.22, 0.7, streak + crest * 0.1));
	// Froth trails behind it for a while.
	foam = max(foam, 0.75 * smoothstep(26.0, 6.0, behind) * smoothstep(0.5, 0.74, torn));
	foam = max(foam, smoothstep(5.4, 7.6, abs(UV.x)) * smoothstep(0.3, 0.7, torn));
	vec3 col = mix(mud_dark, mud, smooth_noise(p * 0.5));
	// Little light gets under the curl.
	col *= mix(0.8, 1.0, smoothstep(0.0, 1.8, behind));
	ALBEDO = mix(col, foam_colour, clamp(foam, 0.0, 1.0) * 0.9);
	ROUGHNESS = mix(0.36, 0.85, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.3;
}
