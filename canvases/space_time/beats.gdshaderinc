// What the drums have struck, along the way before us: for the lines of the sheet, and for the rings of Saturn where they hide it.
// show_beats() in space_time.gd fills it.
uniform sampler2D beats : filter_linear, repeat_disable;     // The drums, along the way before us: kick, snare, and the rest.
uniform float struck = 1.0;      // How strongly they show.
uniform float reach = 4200.0;    // How far ahead that goes.
uniform vec2 us;                 // Where we are, on the sheet,
uniform vec2 way;                // which way we go,
uniform float bend = 0.0;        // and how our way bends: one over the radius, positive to the left.
// Along the way we go and across it, for a place on the sheet. It follows the bend.
vec2 on_way(vec2 place) {
	vec2 e = place - us;
	float a = dot(e, way), c = dot(e, vec2(way.y, -way.x)), k = bend;
	float ka = k * a, kc = 1.0 - k * c;
	float across = (2.0 * c - k * (a * a + c * c)) / (1.0 + sqrt(ka * ka + kc * kc));
	float along = abs(ka) < 0.001 ? a : atan(ka, kc) / k;
	return vec2(along, across);
}
// The kick, the snare and the rest at a place on our way.
vec3 beats_at(vec2 w) { return texture(beats, vec2(w.x / reach, 0.5)).rgb * 1.5 * step(0.0, w.x) * step(w.x, reach); }
