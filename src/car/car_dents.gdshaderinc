// Shared by every material on a car: dents, wear by zone, and soot. All in car space.

const int MAX_DENTS = 12;

// Where this node sits in the car (xyz) and how far dents move it (w, 0 for wheels).
instance uniform vec4 part_at = vec4(0.0, 0.0, 0.0, 1.0);

uniform int dent_count = 0;
uniform vec4 dent_at[12]; // centre, radius
uniform vec4 dent_push[12]; // direction, depth
uniform vec4 zones = vec4(0.0); // front, rear, left, right
uniform float total_wear = 0.0;
uniform float burnt = 0.0;
uniform vec2 half_size = vec2(1.0, 2.25);

varying vec3 car_pos;
varying float hurt; // 0..1 how crushed this spot is
varying float zone_wear;

float fold(vec3 p) {
	// Sheet metal buckles into ridges instead of a smooth bowl.
	float a = abs(sin(dot(p, vec3(9.1, 5.3, 6.7)) + sin(p.z * 6.0) * 1.3));
	float b = abs(sin(dot(p, vec3(-6.3, 8.9, 10.7)) + sin(p.x * 7.0) * 1.1));
	return 0.62 + 0.38 * a + 0.3 * (b - 0.5);
}

vec3 dent_offset(vec3 p) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < dent_count; i++) {
		vec3 d = p - dent_at[i].xyz;
		float along = dot(d, dent_push[i].xyz);
		// Longer along the blow, so it reaches the panel behind the point of contact.
		float q = (dot(d, d) - 0.7 * along * along) / (dent_at[i].w * dent_at[i].w);
		if (q < 1.0) {
			float k = (1.0 - q) * (1.0 - q);
			sum += dent_push[i].xyz * dent_push[i].w * k;
		}
	}
	float len = length(sum);
	return len > 0.0001 ? sum * fold(p) * min(1.0, 0.26 / len) : vec3(0.0);
}

// Returns how crushed the vertex is; p is its place in the car.
float crush(inout vec3 v, inout vec3 n, vec3 p) {
	float crushed = 0.0;
	if (dent_count > 0 && part_at.w > 0.0) {
		vec3 off = dent_offset(p);
		float len = length(off);
		if (len > 0.0005) {
			vec3 a = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
			vec3 b = cross(n, a);
			const float STEP = 0.03;
			vec3 da = a + (dent_offset(p + a * STEP) - off) / STEP;
			vec3 db = b + (dent_offset(p + b * STEP) - off) / STEP;
			vec3 m = cross(da, db);
			n = normalize(m * sign(dot(m, n)) + n * 0.15);
			v += off * part_at.w;
			crushed = clamp(len * 9.0, 0.0, 1.0);
		}
	}
	return crushed;
}

// The worst wear of the zones this point belongs to.
float wear_here(vec3 p) {
	vec2 f = vec2(p.x / half_size.x, p.z / half_size.y);
	vec4 near = vec4(smoothstep(0.1, -0.75, f.y), smoothstep(0.1, 0.75, f.y),
			smoothstep(0.15, -0.8, f.x), smoothstep(0.15, 0.8, f.x));
	vec4 w = zones * near;
	return max(max(w.x, w.y), max(w.z, w.w));
}
