// How deep every place of space-time lies. land.gd has the same sums for the ride; change both together.
uniform vec4 wells[64];          // Place, depth, radius: below 0 where nothing lies in it.
uniform int well_count = 0;
uniform vec2 from_sun;           // From the Sun to us,
uniform float sun_far = 1.0;     // how long that is,
uniform float start = 1.0;       // and how long it was when the journey began.

vec3 well(vec2 e, float r) {     // How deep, and how steep both ways, for a depth of 1.
	const float P = 4.5 * 4.5;
	float q = dot(e, e) / (r * r);          // r below 0 is the same.
	if (q >= P) return vec3(0.0);
	float edge = 1.0 - q / P, w, d;
	if (q < 1.0) { w = 1.0 - q * (2.0 / 3.0 - 0.2 * q); d = -2.0 / 3.0 + 0.4 * q; }
	else { w = 8.0 / 15.0 / sqrt(q); d = -0.5 * w / q; }
	return vec3(w * edge * edge, (d * edge * edge - w * 2.0 * edge / P) * 2.0 / (r * r) * e);
}
// The Sun's wide slope at so far from us, and how steep it is.
float slope_at(vec2 e, out vec2 steep) {
	float dr = (2.0 * dot(e, from_sun) + dot(e, e)) / (length(from_sun + e) + sun_far);
	float x = max(0.0, 1.0 - sun_far / start), dx = -dr / start;
	steep = normalize(from_sun + e) * (0.03 + 0.21 * x * x);
	return 0.03 * dr - start * 0.07 * (3.0 * x * x * dx + 3.0 * x * dx * dx + dx * dx * dx);
}
