shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The board: dark faces with bright edges. UV.x is the distance from the edge.
uniform vec3 tint = vec3(1.0, 0.78, 0.45);
uniform float level = 1.0;
void fragment() {
	float e = UV.x, px = fwidth(e);
	float edge = smoothstep(0.022 + px, 0.022 - px * 0.5, e), inner = smoothstep(0.008 + px, 0.004, abs(e - 0.06)) * 0.35;
	ALBEDO = tint * ((edge * 1.5 + inner) * (0.55 + 0.6 * level) + 0.012);
}
