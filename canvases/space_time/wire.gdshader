shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The board: dark faces with bright edges. UV.x is the distance from the edge.
uniform vec3 tint = vec3(1.0, 0.78, 0.45);
uniform float level = 1.0;
uniform vec4 plain = vec4(0.0);    // One color for the trucks and wheels.
void vertex() {
	// In front of everything else, so that the crest of a ramp never cuts through the board.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.w, POSITION.z, 0.1);
}
void fragment() {
	float e = UV.x, px = fwidth(e);
	float edge = smoothstep(0.022 + px, 0.022 - px * 0.5, e), inner = smoothstep(0.008 + px, 0.004, abs(e - 0.06)) * 0.35;
	ALBEDO = tint * ((edge * 1.5 + inner) * (0.55 + 0.6 * level) + 0.012);
	ALBEDO = mix(ALBEDO, plain.rgb, plain.a);
}
