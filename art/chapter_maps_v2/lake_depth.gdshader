shader_type spatial;
render_mode specular_schlick_ggx;
uniform bool shallow = false;
varying vec2 lake_xz;
void vertex() {
	lake_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	vec2 p = lake_xz;
	float ripples = sin(p.x * 2.2 + sin(p.y * .8 + TIME * .4) * 2.3 + TIME * 1.4);
	ripples *= sin(p.y * 3.2 + cos(p.x * 1.09) * 2.6 - TIME * .9);
	float caustic = pow(max(ripples, 0.0), 3.0);
	ALBEDO = mix(vec3(.026, .092, .128), vec3(.092, .42, .44), caustic * .49);
	EMISSION = vec3(.012, .12, .16) * caustic * .72;
	if (shallow) {
		float contour = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float edge = (1.0 - smoothstep(0.008, 0.18, contour)) * 0.26;
		ALBEDO = mix(vec3(.035, .22, .26), vec3(.13, .49, .48), caustic * .48 + edge);
		EMISSION += vec3(.012, .17, .2) * (.25 + edge);
	}
	ROUGHNESS = .36;
	METALLIC = .22;
}
