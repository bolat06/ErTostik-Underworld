shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

varying float flicker;

void vertex() {
	float phase = float(INSTANCE_ID) * 1.618;
	float t = TIME * .62 + phase;
	vec3 drift = vec3(sin(t) * .56, sin(t * .63) * .31, cos(t * .74) * .45);
	VERTEX += drift / max(.022, length(MODEL_MATRIX[1].xyz));
	flicker = smoothstep(-.45, .91, sin(t * 1.3 + phase));
}

void fragment() {
	ALBEDO = COLOR.rgb * 1.20;
	ALPHA = flicker * .58;
}
