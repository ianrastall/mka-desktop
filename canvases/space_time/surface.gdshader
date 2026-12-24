shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// A world with its real surface, from pictures taken by spacecraft. planet.gdshader draws the others in lines.

uniform int kind = 0;        // 1 Jupiter, 2 Saturn, 5 Earth, 6 Mars, 13 the Moon. The same numbers as in planet.gdshader.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D rings : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform vec3 to_sun = vec3(0.0, 0.0, 1.0);
uniform float turned = 0.0;  // How far it has turned, in radians.
uniform float voice = 0.0;
uniform float level = 1.0;
uniform float clear = 210.0;   // How far it can be seen.

varying vec3 n;
varying vec3 out_there;
varying vec3 sun_here;       // Towards the Sun, in the planet's own directions.
varying float haze;

void vertex() {
	n = normalize(VERTEX);
	out_there = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz);
	sun_here = normalize((inverse(MODEL_MATRIX) * vec4(to_sun, 0.0)).xyz);
	haze = exp(-pow(distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD) / clear, 2.0));
}

void fragment() {
	vec3 p = normalize(n), sunwards = normalize(to_sun);
	vec2 at = vec2(atan(p.x, p.z) - turned, asin(clamp(p.y, -1.0, 1.0)));
	vec2 uv = vec2(fract(at.x / TAU + 0.5), 0.5 - at.y / PI);
	// atan jumps once round the ball; without this the smallest mipmap would show there as a seam.
	vec2 dx = dFdx(at) / vec2(TAU, -PI), dy = dFdy(at) / vec2(TAU, -PI);
	dx.x -= round(dx.x); dy.x -= round(dy.x);
	vec3 ground = textureGrad(surface, uv, dx, dy).rgb;
	float day = dot(normalize(out_there), sunwards);
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), rim = 1.0 - facing;
	float sunlit = smoothstep(-0.12, 0.25, day) * (0.30 + 0.70 * sqrt(max(day, 0.0)));
	vec3 air = vec3(0.0);
	if (kind == 5) {
		// Sunlight glints on the sea, and the clouds drift over their own shadows.
		float sea = smoothstep(0.02, 0.12, ground.b - max(ground.r, ground.g));
		vec3 between = normalize(sunwards + normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz));
		float glint = pow(max(dot(normalize(out_there), between), 0.0), 90.0);
		vec2 drift = vec2(turned * 0.02, 0.0);
		float cloud = textureGrad(clouds, uv - drift, dx, dy).r;
		float shade = textureGrad(clouds, uv - drift + vec2(0.0016, 0.0012), dx, dy).r;
		ground = ground * (1.0 - 0.45 * shade) + sea * glint * vec3(0.55, 0.50, 0.42);
		ground = mix(ground, vec3(0.86, 0.90, 0.95), smoothstep(0.04, 0.85, cloud));
		air = vec3(0.22, 0.50, 1.0) * (0.10 * rim + 0.95 * pow(rim, 3.5));
	} else if (kind == 6) {
		air = vec3(0.85, 0.50, 0.32) * 0.32 * pow(rim, 4.0);
	} else if (kind == 1 || kind == 2) {
		ground *= mix(0.42, 1.0, pow(facing, 0.45));       // A ball of gas darkens towards its edge.
		air = (kind == 1 ? vec3(0.85, 0.66, 0.50) : vec3(0.95, 0.80, 0.52)) * 0.22 * pow(rim, 4.0);
	}
	if (kind == 2 && p.y * sun_here.y < 0.0) {
		// The shadow of the rings.
		vec3 q = p - sun_here * (p.y / sun_here.y);
		sunlit *= 1.0 - 0.85 * textureLod(rings, vec2((length(q) - 1.178) / 1.152, 0.5), 2.0).a;
	}
	vec3 light = ground * (0.11 + 0.95 * sunlit) + air * (0.12 + 0.88 * smoothstep(-0.35, 0.4, day));
	ALBEDO = light * haze * (0.62 * smoothstep(0.0, 0.42, level) + 0.42 * level + voice * 0.25);
}
