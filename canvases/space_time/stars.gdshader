shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The stars that can be seen with the naked eye, each where it is, as bright and of the color it is.
uniform vec3 sun = vec3(0.0, 0.0, 1.0);
uniform float sun_size = 0.01;
uniform float level = 1.0;
uniform float hit = 0.0;         // How strongly the last high sound still rings,
uniform float which = 0.0;       // and which one it was. Another sixth of the stars answers each.
varying vec3 light;
void vertex() {
	vec3 toward = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float magnitude = UV.x, scale = VIEWPORT_SIZE.y / 2160.0;
	float bright = pow(10.0, -0.4 * (magnitude - 2.6) * 0.62);     // The range is narrowed a little, for a screen.
	POINT_SIZE = max(2.5, (5.0 + 21.0 * pow(clamp((4.5 - magnitude) / 5.5, 0.0, 1.1), 1.4)) * scale);
	light = COLOR.rgb * min(bright, 1.15) * mix(0.35, 1.0, smoothstep(0.0, 0.7, level));
	float mine = step(0.83, fract(sin(dot(VERTEX, vec3(127.1, 311.7, 74.7)) + which * 2.399) * 43758.5453));
	light *= 1.0 + 2.6 * hit * mine;
	POINT_SIZE *= 1.0 + 0.55 * hit * mine;
	light *= smoothstep(1.0, 3.5, acos(clamp(dot(toward, normalize(sun)), -1.0, 1.0)) / sun_size);
}
void fragment() {
	float r = length(POINT_COORD - 0.5) * 2.0;
	ALBEDO = light * (smoothstep(0.55, 0.15, r) + 0.35 * pow(max(0.0, 1.0 - r), 2.0));      // A point, and the glow round it.
}
