shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// A world with its real surface, from pictures taken by spacecraft, in the light of the Sun.
#include "noise.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D night : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D rings : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform vec3 tint = vec3(1.0);
uniform vec4 plain = vec4(0.0);  // Its true color, over how bright the map is in the middle, where the map is colored too strongly. In alpha how much.
uniform float rough = 0.0;       // How much the ground stands out. 0 is a world of clouds.
uniform float rugged = 0.0;      // How far from round it is.
uniform float seed = 0.0;
uniform bool earth = false;
uniform bool ringed = false;
uniform vec4 air = vec4(0.0);
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;      // How far it has turned, in radians.
uniform float level = 1.0;
uniform vec4 egg = vec4(1.0, 0.0, 0.0, 0.0);      // Which way it would be drawn out, and how much to take away.
varying vec3 n;
varying vec3 sun_here;           // Towards the Sun, in the world's own directions.
varying vec3 eye;
varying vec3 below;

float lumps(vec3 p) { return (noise(p * 1.7 + seed) - 0.5) * 0.75 + (noise(p * 4.1 + seed * 2.0) - 0.5) * 0.30; }
void vertex() {
	n = normalize(VERTEX);
	if (rugged > 0.0) VERTEX *= 1.0 + rugged * lumps(n);
	mat4 back = inverse(MODEL_MATRIX);
	sun_here = normalize((back * vec4(to_sun, 0.0)).xyz);
	below = normalize((back * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
	eye = (back * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	// Near the edge a wide view draws a ball out like an egg. It is pressed together that way by as much, so that it looks round.
	vec3 off_ = mat3(MODEL_MATRIX) * VERTEX;
	VERTEX -= inverse(mat3(MODEL_MATRIX)) * egg.xyz * (egg.w * dot(egg.xyz, off_));
}
float bright(vec2 uv, vec2 dx, vec2 dy) { return dot(textureGrad(surface, uv, dx, dy).rgb, vec3(0.35, 0.5, 0.15)); }
void fragment() {
	vec3 p = normalize(n), to_eye = normalize(eye - p);
	vec2 at = vec2(atan(p.x, p.z) - turned, asin(clamp(p.y, -1.0, 1.0)));
	vec2 uv = vec2(fract(at.x / TAU + 0.5), 0.5 - at.y / PI);
	// atan jumps once round the ball; without this the smallest mipmap would show there as a seam.
	vec2 dx = dFdx(at) / vec2(TAU, -PI), dy = dFdy(at) / vec2(TAU, -PI);
	dx.x -= round(dx.x); dy.x -= round(dy.x);
	vec3 ground = textureGrad(surface, uv, dx, dy).rgb * tint;
	ground = mix(ground, plain.rgb * dot(ground, vec3(0.3, 0.5, 0.2)), plain.a);
	vec3 up = p;
	if (rugged > 0.0) {              // How the ground leans where it is lumpy.
		vec3 a = normalize(cross(p, vec3(0.31, 0.9, 0.3))), b = cross(p, a);
		float h = lumps(p);
		up = normalize(p - rugged * ((lumps(p + a * 0.02) - h) * a + (lumps(p + b * 0.02) - h) * b) / 0.02);
	}
	float px = length(fwidth(p));
	if (rough > 0.0) {
		vec3 east = normalize(vec3(p.z, 0.0, -p.x) + 1e-5), north = cross(p, east);
		vec2 texel = 1.0 / vec2(textureSize(surface, 0));
		vec2 e = max(texel, vec2(length(vec2(dx.x, dy.x)), length(vec2(dx.y, dy.y))));
		float h = bright(uv, dx, dy);
		vec2 g = vec2(bright(uv + vec2(e.x, 0.0), dx, dy) - h, h - bright(uv + vec2(0.0, e.y), dx, dy)) / (e * vec2(TAU, PI));
		up -= (east * g.x + north * g.y) * rough * 0.010;
		// Closer than any picture of it: fine ground, no larger than what the picture can show.
		float shade = 0.0;
		vec3 lean = vec3(0.0);
		vec3 own = vec3(cos(turned) * p.x - sin(turned) * p.z, p.y, cos(turned) * p.z + sin(turned) * p.x);
		for (int i = 0; i < 4; i++) {
			float s = 90.0 * pow(2.7, float(i)), show = smoothstep(0.7, 0.2, px * s);
			if (show <= 0.0) break;
			float v = noise(own * s + seed);
			shade += (v - 0.5) * show * 0.16;
			lean += (vec3(noise(own * s + seed + vec3(0.35, 0.0, 0.0)), noise(own * s + seed + vec3(0.0, 0.35, 0.0)), noise(own * s + seed + vec3(0.0, 0.0, 0.35))) - v) * show;
		}
		ground *= 1.0 + shade * min(rough, 1.0);
		up -= (lean - p * dot(lean, p)) * 0.55 * min(rough, 1.0);
		up = normalize(up);
	}
	float round_day = dot(p, sun_here), day = dot(up, sun_here) * smoothstep(-0.10, 0.10, round_day);
	float facing = clamp(dot(p, to_eye), 0.0, 1.0);
	float soft = mix(0.02, 0.16, air.a);
	float sunlit = rough > 0.0 && !earth ? pow(max(day, 0.0), 0.8) : smoothstep(-soft, 1.0, day) * 0.9 + 0.1 * max(day, 0.0);
	if (rough == 0.0) sunlit *= mix(0.35, 1.0, pow(facing, 0.5));       // A ball of clouds darkens towards its edge.
	vec3 lamps = vec3(0.0);
	if (earth) {
		// Sunlight glints on the sea, the clouds drift over their own shadows, and on the night side the cities burn.
		float sea = smoothstep(0.02, 0.12, ground.b - max(ground.r, ground.g));
		float glint = pow(max(dot(p, normalize(sun_here + to_eye)), 0.0), 140.0);
		vec2 drift = vec2(turned * 0.02, 0.0);
		float cloud = textureGrad(clouds, uv - drift, dx, dy).r;
		float shade = textureGrad(clouds, uv - drift + vec2(0.0014, 0.0010), dx, dy).r;
		ground = ground * (1.0 - 0.5 * shade) + sea * glint * vec3(1.3, 1.15, 0.9);
		ground = mix(ground, vec3(0.90, 0.93, 0.97), smoothstep(0.04, 0.85, cloud));
		lamps = textureGrad(night, uv, dx, dy).rgb * vec3(1.3, 1.0, 0.65) * smoothstep(0.05, -0.12, round_day) * (1.0 - 0.8 * cloud) * 1.6;
	}
	if (ringed && p.y * sun_here.y < 0.0) {        // The shadow of the rings.
		vec3 q = p - sun_here * (p.y / sun_here.y);
		sunlit *= 1.0 - 0.85 * textureLod(rings, vec2((length(q) - 1.178) / 1.152, 0.5), 1.0).a;
	}
	// The Sun lights it from where the Sun is. The night side is lifted, as in a long exposure, so that it is no black disc.
	vec3 light = ground * ((earth ? vec3(0.035, 0.038, 0.046) : rough == 0.0 ? vec3(0.055) : vec3(0.115, 0.118, 0.127)) + vec3(1.55, 1.50, 1.42) * sunlit) + lamps;
	float haze = air.a * pow(1.0 - facing, 3.0);
	light = mix(light, air.rgb * 1.25 * smoothstep(-0.25, 0.55, round_day), clamp(haze + air.a * 0.06, 0.0, 0.9));
	ALBEDO = light * level;
}
