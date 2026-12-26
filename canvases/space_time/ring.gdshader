shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The rings of a planet, at their true distances from it in radii of the planet.
uniform int planet = 0;      // 1 Jupiter, 2 Saturn, 3 Uranus, 4 Neptune
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;
uniform float level = 1.0;
uniform vec4 egg = vec4(1.0, 0.0, 0.0, 0.0);      // Which way it would be drawn out, and how much to take away.
varying vec3 at;             // In radii of the planet.
varying vec3 sunwards;
varying float haze;
varying float over;          // How far our eyes are from their plane, in the same. Where we cross it they thin out.
float line(float x, float wide) {
	float px = clamp(fwidth(x), 1e-5, 0.3), w = max(wide, px * 1.2);
	return smoothstep(w * 0.5 + px * 0.7, w * 0.5 - px * 0.2, abs(x)) * min(1.0, wide / w + 0.2);
}
float band(float r, float a, float b) { float px = fwidth(r); return smoothstep(a - px, a + px, r) * smoothstep(b + px, b - px, r); }
void vertex() {
	at = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sunwards = normalize((inverse(MODEL_MATRIX) * vec4(to_sun, 0.0)).xyz);
	float d = distance(w, CAMERA_POSITION_WORLD);
	haze = smoothstep(4.0, 60.0, d);
	over = abs((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).y);
	// Near the edge a wide view draws a ball out like an egg. It is pressed together that way by as much, so that it looks round.
	vec3 off_ = mat3(MODEL_MATRIX) * VERTEX;
	VERTEX -= inverse(mat3(MODEL_MATRIX)) * egg.xyz * (egg.w * dot(egg.xyz, off_));
}
void fragment() {
	float r = length(at), a = atan(at.x, at.z) - turned, on = 0.0;
	if (planet == 2) {
		float fine = r * 90.0, px = fwidth(fine);
		float grooves = mix(0.5 + 0.5 * sin(fine) * sin(fine * 0.37 + 1.0), 0.5, smoothstep(0.8, 2.5, px));
		on = band(r, 1.24, 1.53) * 0.16 + band(r, 1.53, 1.95) * (0.42 + 0.34 * grooves) + band(r, 2.03, 2.27) * (0.26 + 0.18 * grooves) * (1.0 - line(r - 2.214, 0.008));
		on += line(r - 1.53, 0.008) * 0.5 + line(r - 1.95, 0.010) * 0.9 + line(r - 2.03, 0.008) * 0.6 + line(r - 2.27, 0.008) * 0.7;
		on *= 0.62;
	} else if (planet == 1) on = band(r, 1.72, 1.81) * 0.10 + line(r - 1.81, 0.004) * 0.15;
	else if (planet == 3) on = line(r - 2.0, 0.0035) * 0.9 + (line(r - 1.64, 0.0005) + line(r - 1.75, 0.0005) + line(r - 1.79, 0.0005) + line(r - 1.87, 0.0005)) * 0.5;
	else on = line(r - 2.54, 0.0014) * (0.35 + 0.9 * smoothstep(0.75, 0.95, sin(a * 1.0)) ) + line(r - 2.15, 0.0045) * 0.35;
	// Beads that show it going round.
	on *= 0.85 + 0.15 * sin(a * 24.0);
	// The shadow of the planet.
	float along = dot(at, sunwards);
	float across = length(at - sunwards * along);
	on *= along < 0.0 ? smoothstep(0.93, 1.03, across) * 0.9 + 0.1 : 1.0;
	ALBEDO = color * on * haze * smoothstep(0.02, 0.35, over) * 0.8 * level;
}
