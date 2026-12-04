shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

uniform int region = 0;
uniform vec4 ground_color : source_color = vec4(.34, .34, .35, 1.0);
uniform vec4 detail_color : source_color = vec4(.65, .58, .52, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1, 0)), u.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1, 1)), u.x), u.y);
}
float joint(vec2 cell, float w) {
	vec2 edge = min(cell, 1.0 - cell);
	return smoothstep(0.0, w, min(edge.x, edge.y));
}
float hex_edge(vec2 p) {
	vec2 span = vec2(1.0, 1.73205);
	vec2 a = mod(p, span) - span * .5;
	vec2 b = mod(p - span * .5, span) - span * .5;
	vec2 q = abs(dot(a, a) < dot(b, b) ? a : b);
	return max(q.x, dot(q, vec2(.5, .866025)));
}
void fragment() {
	vec2 p = world.xz;
	float grit = grain(p * 31.0);
	float cloudy = grain(p * .62);
	float fine = grain(p * 6.1);
	vec3 base = mix(ground_color.rgb, pow(COLOR.rgb, vec3(.53)), .09);
	float lightness = .84 + .17 * cloudy + .13 * fine + .08 * grit;
	float seam = 1.0;
	float detail = 0.0;
	ROUGHNESS = .88;

	if (region == 0) {
		float ridges = p.x * .61 + p.y * 1.2 + cloudy * 2.7;
		detail = smoothstep(.89, .99, abs(sin(ridges))) * .19;
		lightness -= grain(p * 1.35) * .14;
	}
	if (region == 1) {
		vec2 board = vec2(p.x * .29, p.y * 1.42);
		board.x += .5 * mod(floor(board.y), 2.0);
		float cell_tone = hash21(floor(board));
		float wood = sin(p.y * 43.0 + 4.8 * grain(p * vec2(.53, 6.9)));
		float deck = smoothstep(.10, .23, grain(p * .39) + .25);
		seam = mix(1.0, .45 + .55 * joint(fract(board), .05), deck);
		lightness += deck * ((cell_tone - .5) * .31 + wood * .06);
		detail = .15 * grain(p * 1.3);
	}
	if (region == 2) {
		float salt = .49 + .5 * sin(p.y * 2.6 + p.x * .42 + cloudy * 2.85);
		detail = smoothstep(.86, 1.0, salt) * .61;
		lightness += .12 * sin(p.y * 1.85 + cloudy * 1.8);
		ROUGHNESS = .62;
	}
	if (region == 3) {
		float faceting = hex_edge(p * .73);
		seam = 1.0 - smoothstep(.450, .497, faceting) * .56;
		detail = smoothstep(.402, .45, faceting) * (1.0 - smoothstep(.454, .471, faceting)) * .46;
		lightness -= .15 + cloudy * .22;
		EMISSION = detail_color.rgb * detail * .08;
		ROUGHNESS = .35;
	}
	if (region == 4) {
		vec2 blocks = vec2(p.x * .78, p.y * 1.24);
		blocks.x += .5 * mod(floor(blocks.y), 2.0);
		seam = .52 + joint(fract(blocks), .062) * .48;
		lightness *= .72 + hash21(floor(blocks)) * .32;
		detail = .09 * grit;
	}
	if (region == 5) {
		vec2 slab = vec2(p.x * .42 + .11 * p.y, p.y * .50);
		slab.x += .5 * mod(floor(slab.y), 2.0);
		seam = .71 + joint(fract(slab), .023) * .29;
		lightness *= .84 + hash21(floor(slab)) * .19;
		float apron = 1.0 - smoothstep(.045, .100, abs(abs(p.x) - 1.1));
		float near_shaft = 1.0 - step(0.0, p.y + 6.05);
		float foot = smoothstep(6.43, 6.7, p.y) * (1.0 - smoothstep(9.5, 9.88, p.y));
		detail = apron * (near_shaft + foot) * .38;
	}
	ALBEDO = mix(base * lightness * seam, detail_color.rgb * lightness, detail);
}
