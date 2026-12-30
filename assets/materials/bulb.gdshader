shader_type spatial;
render_mode unshaded, shadows_disabled;
// Fairground bulbs. COLOR.rgb is the glass, COLOR.a its place in the chase, 0 to 1.

uniform float energy = 6.0;
uniform float speed = 0.45;
/// Share of the bulbs still working.
instance uniform float alive = 1.0;

varying flat float glow;

void vertex() {
	float at = COLOR.a;
	float wave = fract(at - TIME * speed);
	glow = mix(0.45, 1.0, smoothstep(0.0, 0.15, wave) * (1.0 - smoothstep(0.55, 0.8, wave)));
	// Which ones die is a hash of the place, so each fall loses the same bulbs.
	float pick = fract(sin(dot(floor(UV2 + VERTEX.xy * 3.0) + at * 61.0, vec2(12.99, 78.23))) * 43758.5);
	glow *= step(pick, alive - 0.0001);
}

void fragment() {
	ALBEDO = mix(vec3(0.16, 0.13, 0.10), COLOR.rgb * energy, glow);
}
