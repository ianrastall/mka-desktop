// The lit squares, on the way before us. They are what the viewer looks at. pattern.gd says which are lit. A row lights up far ahead
// of us, at the half beat it belongs to, and comes towards us, bright all the way; it is dimming as it nears us
// and out when it gets here. Further off, what is to come glows faintly. For the sheet and the rings of Saturn.
uniform sampler2D sound : filter_nearest, repeat_disable;   // The sound itself, for the grooves of the rings: a column for each lane, a line for each moment, of which PAST have been heard.
uniform float slot = 0.0;        // The moment, counted in those lines.
uniform sampler2D lit : filter_nearest, repeat_disable;     // The lights: a line for each row, with the color of each square and how strongly it is lit.
uniform float gone = 0.0;        // The moment, counted in rows of lights.
uniform float pulse = 0.0;       // How hard the kick strikes now: all that is lit answers.
uniform vec2 us;                 // Where we are, on the sheet,
uniform vec2 way;                // which way we go,
uniform float bend = 0.0;        // and how our way bends: one over the radius, positive to the left.
uniform float lane = 850.0;      // How wide a square is,
uniform float row = 95.0;        // and how long. Rows times the rows a second is how fast they come.
uniform float reach = 4200.0;    // Where they have faded.
uniform float ahead = 1400.0;    // How far before us a row lights up.
uniform vec3 color_low;          // For what else answers the drums.
uniform vec3 color_high;
uniform float over = 14.0;       // How high we are over them. Right under us they would fill half the picture and flash by.
uniform float squares = 1.0;     // How bright they are.
const float ACROSS = 8.0;
const float LIGHTS_KEPT = 48.0;
const float LIGHTS_PAST = 16.0;
const float PAST = 40.0;

// Along the way we go and across it, for a place on the sheet. It follows the bend.
vec2 on_way(vec2 at) {
	vec2 e = at - us;
	float a = dot(e, way), c = dot(e, vec2(way.y, -way.x)), k = bend;
	float ka = k * a, kc = 1.0 - k * c;
	float across = (2.0 * c - k * (a * a + c * c)) / (1.0 + sqrt(ka * ka + kc * kc));
	float along = abs(ka) < 0.001 ? a : atan(ka, kc) / k;
	return vec2(along, across);
}
vec3 lights(vec2 at) {
	vec2 w = on_way(at);
	if (w.x < -row || w.x > reach * 1.2) return vec3(0.0);
	vec2 q = vec2(gone + (w.x - ahead) / row, ACROSS * 0.5 - w.y / lane), id = floor(q), f = fract(q);
	vec2 px = max(vec2(length(vec2(dFdx(w.x), dFdy(w.x))) / row, length(vec2(dFdx(w.y), dFdy(w.y))) / lane), 1e-4);
	float back = id.x - floor(gone) + LIGHTS_PAST;
	if (back < 0.0 || back >= LIGHTS_KEPT || id.y < 0.0 || id.y >= ACROSS) return vec3(0.0);
	vec4 light = texelFetch(lit, ivec2(int(id.y), int(back)), 0);
	if (light.a < 0.02) return vec3(0.0);
	// A gap all round, so that the squares can be told apart.
	vec2 m = min(f, 1.0 - f), wide = vec2(0.08, 0.06);
	vec2 edge = smoothstep(wide, wide + px, m);
	float gap = mix(edge.x * edge.y, (1.0 - 2.0 * wide.x) * (1.0 - 2.0 * wide.y), smoothstep(0.3, 1.0, max(px.x, px.y)));
	float rim = 1.0 - smoothstep(0.0, 0.10, min((m.x - wide.x) * row / lane, m.y - wide.y));
	float to_come = id.x - gone;                   // In rows: 0 when it comes, less than that afterwards.
	float bright = to_come > 0.0 ? 0.03 + 0.06 * exp(-to_come / 4.0) : 0.0;
	bright = mix(bright, (0.85 + 0.75 * exp(min(to_come, 0.0) * 0.8)) * (1.0 + 0.30 * pulse), smoothstep(0.24, 0.0, to_come));
	// They dim on the second half of the way to us, and are out when they get here.
	float fade = bright * smoothstep(0.04, 0.45, w.x / ahead) * smoothstep(0.8, 3.0, w.x / max(over, 1.0)) * smoothstep(reach * 1.2, reach * 0.8, w.x);
	return light.rgb * (0.62 + 0.75 * rim) * light.a * gap * fade * squares;
}
