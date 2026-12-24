shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Saturn's rings as they are, from a strip of color and thickness. ring.gdshader draws those of the other planets.
uniform sampler2D strip : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;
uniform float voice = 0.0;
uniform vec4 plucks[12];     // Notes: which ringlet, in radii of the planet, how strong, seconds since
uniform int pluck_count = 0;
uniform float level = 1.0;
uniform vec4 cues;           // Kick, snare, low notes, high notes: each has pieces of the rings that light up for it.
uniform float clear = 210.0;   // How far it can be seen.
varying vec3 at;             // In radii of the planet.
varying vec3 sunwards;
varying vec3 eye;
varying float haze;
varying float close;
void vertex() {
	at = VERTEX;
	mat4 back = inverse(MODEL_MATRIX);
	sunwards = normalize((back * vec4(to_sun, 0.0)).xyz);
	eye = (back * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	haze = exp(-pow(d / clear, 2.0));
	close = smoothstep(1.0, 6.0, d);
}
void fragment() {
	float r = length(at), x = (r - 1.178) / 1.152;
	vec4 ring = texture(strip, vec2(x, 0.5)) * step(0.0, x) * step(x, 1.0);
	vec3 light = ring.rgb * 1.9;
	// Bright patches that show it going round.
	light *= 0.94 + 0.06 * sin((atan(at.x, at.z) - turned) * 24.0);
	// From the dark side only the light that comes through is seen.
	light *= eye.y * sunwards.y > 0.0 ? 1.0 : 0.25 + 0.5 * (1.0 - ring.a);
	// The shadow of the planet.
	float along = dot(at, sunwards), across = length(at - sunwards * along);
	light *= along < 0.0 ? smoothstep(0.97, 1.02, across) * 0.95 + 0.05 : 1.0;
	// Each note runs round a ringlet of its own.
	for (int i = 0; i < pluck_count; i++) {
		float d = (r - plucks[i].x) / (0.006 + 0.02 * plucks[i].z);
		light += mix(vec3(1.0, 0.50, 0.16), vec3(1.0, 0.93, 0.62), plucks[i].w) * plucks[i].y * exp(-d * d) * ring.a;
	}
	vec2 piece = vec2(r * 46.0, (atan(at.x, at.z) / 6.2831853 + 0.5) * 220.0), id = floor(piece), in_ = min(fract(piece), 1.0 - fract(piece)), px = fwidth(piece);
	float own = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	float cue = own < 0.05 ? cues.x : own < 0.10 ? cues.y : own < 0.14 ? cues.z : own < 0.18 ? cues.w : 0.0;
	vec3 tint = own < 0.05 ? vec3(0.35, 0.65, 1.0) : own < 0.10 ? vec3(1.0, 0.35, 0.65) : own < 0.14 ? vec3(1.0, 0.55, 0.15) : vec3(0.35, 1.0, 0.8);
	light += tint * cue * smoothstep(0.04, 0.04 + px.x, in_.x) * smoothstep(0.03, 0.03 + min(px.y, 0.4), in_.y) * (1.0 - smoothstep(0.4, 1.0, px.x)) * 0.9 * ring.a;
	ALBEDO = light * haze * (0.62 * smoothstep(0.0, 0.42, level) + 0.42 * level + voice * 0.25);
	ALPHA = ring.a * close;
}
