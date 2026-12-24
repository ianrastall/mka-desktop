shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A note: a block of light that rises from the sheet and sinks back.
varying vec4 c;
varying vec3 at;
varying float haze;
void vertex() {
	c = COLOR; at = VERTEX;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 150.0, 2.0)) * smoothstep(3.0, 12.0, d);
}
void fragment() {
	vec3 e = 0.5 - abs(at), px = max(fwidth(at), vec3(1e-5)), on = smoothstep(px * 2.0, px * 0.6, e);
	float edge = max(on.x * on.y, max(on.y * on.z, on.x * on.z));
	ALBEDO = c.rgb * c.a * haze * (edge * 1.5 + 0.10 + 0.34 * smoothstep(-0.5, 0.5, at.y));
}
