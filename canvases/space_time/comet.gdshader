shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A comet: its head at UV.y = 0, and its tail blown away from the Sun.
uniform float level = 1.0;
uniform float turning = 0.0;
uniform float now = 0.0;
varying vec4 c;
varying float haze;
void vertex() {
	c = COLOR;
	// Where it has gone since, or will come from: INSTANCE_CUSTOM holds when we pass it, and its speed.
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + INSTANCE_CUSTOM.yzw * (now - INSTANCE_CUSTOM.x);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	float d = distance(w, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / 190.0, 2.0)) * smoothstep(14.0, 42.0, d);
}
void fragment() {
	float x = UV.x * 2.0 - 1.0, y = clamp(UV.y, 0.0, 1.0), wide = 0.10 + 0.75 * sqrt(y);
	float across = x / wide;
	float streaks = 0.65 + 0.35 * sin(across * 17.0 + sin(y * 6.0 - turning * 9.0) * 1.3);
	float on = exp(-across * across * 2.2) * pow(1.0 - y, 1.7) * smoothstep(0.0, 0.03, y) * streaks * 0.5 + exp(-across * across * 60.0) * pow(1.0 - y, 2.5) * 0.7;
	vec2 head = vec2(x * 0.5, (y - 0.03) * 7.0);
	on += exp(-dot(head, head) * 90.0) * 1.8;
	ALBEDO = mix(vec3(1.0, 0.93, 0.8), c.rgb, smoothstep(0.0, 0.25, y)) * on * haze * clamp(level * 1.5, 0.0, 1.0);
}
