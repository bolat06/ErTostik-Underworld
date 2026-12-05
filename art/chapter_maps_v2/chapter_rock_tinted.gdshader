shader_type spatial;
// V4 chapter rock (art/chapter_maps_v2/chapter_rock.gdshader) with a colour uniform
// instead of vertex colour, for the generated wall blocks of the full campaign.
render_mode diffuse_burley, specular_disabled, cull_disabled;

varying vec3 rock_position;
uniform vec4 trace_tint : source_color = vec4(0.86, 0.6, 0.36, 1.0);
uniform float strata_strength : hint_range(0.0, 1.0) = 0.24;
uniform float glimmer : hint_range(0.0, 1.0) = 0.04;
uniform vec4 base_color : source_color = vec4(0.4, 0.4, 0.4, 1.0);

void vertex() {
	rock_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 uv = fract(p);
	vec2 ease = uv * uv * (3.0 - 2.0 * uv);
	return mix(mix(hash21(cell), hash21(cell + vec2(1, 0)), ease.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1, 1)), ease.x), ease.y);
}

void fragment() {
	vec2 p = rock_position.xz + vec2(0.48, 0.91) * rock_position.y;
	float bedrock = grain(p * 2.0) * 0.56 + grain(p * 8.0) * 0.28 + grain(p * 35.0) * 0.16;
	float striation = sin(rock_position.y * 16.0 + p.x * 0.72 + grain(p * 1.1) * 1.8);
	float roughness_mix = 0.73 + bedrock * 0.47 + striation * 0.047;
	float bands = grain(vec2(p.x * .91 + p.y * .42, p.y * 2.17 - p.x * .24));
	float veins = smoothstep(.911, .986, bands) * grain(p * 12.0);
	vec3 base = base_color.rgb * roughness_mix;
	ALBEDO = mix(base, trace_tint.rgb * .63, veins * strata_strength);
	EMISSION = trace_tint.rgb * veins * glimmer;
	ROUGHNESS = 1.0;
}
