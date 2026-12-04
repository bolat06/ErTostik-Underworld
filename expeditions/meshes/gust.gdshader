shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float direction = 1.0;
uniform float opacity = 0.26;
void fragment() {
	vec2 uv = UV;
	float bank = smoothstep(0.01, 0.22, uv.x) * (1.0 - smoothstep(.79, .99, uv.x));
	float edge = smoothstep(0.01, 0.16, uv.y) * (1.0 - smoothstep(.84, .99, uv.y));
	float streak = pow(abs(sin(uv.y * 72.0 + .77 * sin(uv.y * 45.9))), 11.0);
	float pulse = smoothstep(.39,.92,fract(uv.x * 2.3 + uv.y * 2.0 - TIME * 2.9 * direction));
	ALBEDO = vec3(.78,.91,1.0);
	ALPHA = opacity * bank * edge * (.13 + .87 * streak * pulse);
}
