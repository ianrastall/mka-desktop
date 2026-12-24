shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Small galaxies that drift over the sheet: whoever rides here is larger than they are.
uniform float level = 1.0;
uniform float turning = 0.0;
varying vec4 c;
varying float haze;
void vertex() {
	c = COLOR;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 130.0, 2.0)) * smoothstep(7.0, 26.0, d);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p), a = atan(p.y, p.x) + turning * (0.3 + c.a);
	float arm = pow(0.5 + 0.5 * cos(2.0 * a + log(r + 0.03) * 5.5), 3.0);
	float speck = fract(sin(dot(floor(p * 46.0), vec2(12.99, 78.23))) * 43758.5);
	float on = exp(-r * r * 60.0) * 1.6 + arm * exp(-r * 3.4) * smoothstep(1.0, 0.75, r) * (0.45 + 1.4 * step(0.86, speck));
	ALBEDO = mix(c.rgb, vec3(1.0, 0.9, 0.75), exp(-r * 7.0)) * on * haze * (0.5 + 0.5 * level);
}
