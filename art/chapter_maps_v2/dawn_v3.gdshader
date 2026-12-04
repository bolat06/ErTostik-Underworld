shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float hash21(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}
float cloud(vec2 q) {
	vec2 b = floor(q);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(q));
	return mix(mix(hash21(b),hash21(b+vec2(1,0)),u.x),
		mix(hash21(b+vec2(0,1)),hash21(b+vec2(1,1)),u.x),u.y);
}
void fragment() {
	vec2 q = p;
	float heat = 1.0 - smoothstep(1.5, 28.0, length((q - vec2(-3.0,-16.0)) * vec2(.49,1.0)));
	float haze = cloud(vec2(q.x * .095 + TIME * .011,q.y * .31));
	haze += cloud(vec2(q.x * .18 - TIME * .016,q.y * .43)) * .45;
	vec3 color = mix(vec3(.053,.066,.125),vec3(.41,.228,.225),heat * .69);
	float ridge_x = q.x * .44;
	float ridge = -14.0 - cloud(vec2(ridge_x,3.0)) * 4.8 - sin(ridge_x * .72) * .76;
	float silhouettes = exp(-abs(q.y - ridge) * .33) * smoothstep(.01,1.1,ridge - q.y);
	color = mix(color,vec3(.104,.098,.16),silhouettes * .61);
	color = mix(color,vec3(.28,.295,.405),smoothstep(.36,1.21,haze) * .38);
	color += vec3(.19,.085,.031) * heat * smoothstep(.15,1.25,haze);
	ALBEDO = color;
}
