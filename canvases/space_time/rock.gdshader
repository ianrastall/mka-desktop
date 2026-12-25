shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// The small bodies of the belts: bare rock and ice in hard sunlight.
#include "noise.gdshaderinc"
uniform vec3 to_sun;
uniform float level = 1.0;
uniform vec3 hit = vec3(0.0);    // What the drums throw at them, from the sheet below.
varying vec3 p;
varying vec3 n;
varying vec4 c;
varying float seen;
void vertex() {
	p = VERTEX + COLOR.a * 37.0;
	c = COLOR;
	n = normalize((transpose(inverse(MODEL_MATRIX)) * vec4(NORMAL, 0.0)).xyz);
	seen = smoothstep(17000.0, 12000.0, distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD));
}
void fragment() {
	float px = length(fwidth(p)), shade = 0.0;
	vec3 lean = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float s = 5.0 * pow(3.1, float(i)), show = smoothstep(0.7, 0.2, px * s);
		if (show <= 0.0) break;
		float v = noise(p * s);
		shade += (v - 0.5) * show * 0.35;
		lean += (vec3(noise(p * s + vec3(0.35, 0.0, 0.0)), noise(p * s + vec3(0.0, 0.35, 0.0)), noise(p * s + vec3(0.0, 0.0, 0.35))) - v) * show;
	}
	float day = max(dot(normalize(normalize(n) - lean * 0.8), normalize(to_sun)), 0.0);
	ALBEDO = c.rgb * (1.0 + shade) * (0.015 + 0.75 * day) * level * seen;
	ALBEDO += (c.rgb + 0.15) * hit * max(0.45 - 0.55 * normalize(n).y, 0.0) * seen;
}
