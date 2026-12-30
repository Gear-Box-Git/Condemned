shader_type spatial;
render_mode world_vertex_coords;
// A hanging cable between two points. VERTEX.yz is the way out from its middle.

uniform vec3 from = vec3(0.0);
uniform vec3 to = vec3(1.0, 0.0, 0.0);
uniform float sag = 2.0;
/// Metres to one side of the middle of the towers, at the end that stays and at this end.
uniform float side = 0.0;
uniform float level = 2.1;
uniform float thick = 0.045;

void vertex() {
	float t = UV.x;
	vec3 run = to - from;
	vec3 across = normalize(vec3(-run.z, 0.0, run.x));
	vec3 up = normalize(cross(across, run));
	vec3 p = mix(from, to, t) - vec3(0.0, sag * 4.0 * t * (1.0 - t), 0.0);
	p += across * mix(sign(side) * level, side, t);
	vec3 out_way = up * NORMAL.y + across * NORMAL.z;
	VERTEX = p + out_way * thick;
	NORMAL = out_way;
}

void fragment() {
	ALBEDO = vec3(0.05, 0.05, 0.055);
	ROUGHNESS = 0.5;
	METALLIC = 0.4;
}
