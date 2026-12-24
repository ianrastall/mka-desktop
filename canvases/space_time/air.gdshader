shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The air of a world, seen against space beyond its edge. The ball it is drawn on is larger than the world.
uniform vec4 air;
uniform vec3 to_sun;
uniform float level = 1.0;
varying vec3 there;
varying vec3 eye;
varying vec3 sun_here;
void vertex() {
	there = VERTEX;
	mat4 back = inverse(MODEL_MATRIX);
	eye = (back * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	sun_here = normalize((back * vec4(to_sun, 0.0)).xyz);
}
void fragment() {
	vec3 d = normalize(there - eye), low = eye - d * dot(eye, d);       // Where the line of sight is nearest to the ground.
	float r = length(low), thin = exp(-max(r - 1.0, 0.0) * 75.0) * smoothstep(1.075, 1.05, r);
	float day = dot(low / r, sun_here);
	// Low in the west and east its light is red.
	vec3 c = mix(mix(air.rgb, vec3(1.0, 0.45, 0.18), 0.6), air.rgb, smoothstep(-0.1, 0.35, day)) * smoothstep(-0.30, 0.35, day);
	ALBEDO = c * thin * air.a * 1.3 * level;
}
