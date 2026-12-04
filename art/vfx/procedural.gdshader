shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float phase = 0.0;
uniform float opacity = 1.0;
uniform int style = 0;
uniform float seed = 0.0;
uniform sampler2D cloud_noise : repeat_enable, filter_linear;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float n = noise(p * 5.0 + vec2(seed, -phase * 2.0));
	float mask = 0.0;
	float bright = 0.0;
	if (style == 0 || style == 1 || style == 10) {
		// UVs follow the length and width of a procedural ribbon.
		float ridge = 1.0 - abs(UV.y * 2.0 - 1.0);
		float ends = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.75, 1.0, UV.x));
		float line = exp(-abs(UV.y - 0.77) * 33.0);
		float cut = style == 1 ? smoothstep(0.28, 0.52, noise(UV * vec2(19, 4) - phase)) : 1.0;
		mask = ends * max(pow(ridge, 1.6) * 0.7, line) * cut;
		bright = max(line, ridge * ridge * 0.45);
		if (style == 10) {
			mask *= 0.5 + 0.5 * sin(UV.x * 55.0 - phase * 15.0);
		}
	} else if (style == 2) {
		n = mix(n, texture(cloud_noise, UV * 1.7 + vec2(seed * 0.06, phase * 0.19)).r, 0.58);
		mask = (1.0 - smoothstep(0.2, 1.0, r + n * 0.33)) * (0.24 + n * 0.63);
		bright = n * n;
	} else if (style == 3) {
		// Solid boundary, broken inner band and inward-pointing ticks.
		float boundary = 1.0 - smoothstep(0.018, 0.044, abs(r - 0.88));
		float ticks = step(0.61, cos(a * 24.0)) * smoothstep(0.66, 0.70, r) * (1.0 - smoothstep(0.83, 0.88, r));
		float inner = (1.0 - smoothstep(0.02, 0.035, abs(r - 0.61))) * step(-0.2, cos(a * 12.0));
		mask = max(boundary, max(ticks * 0.9, inner * 0.38)) + (1.0 - smoothstep(0.0, 0.88, r)) * 0.17;
		bright = boundary * 0.78 * smoothstep(0.12, 0.95, phase);
	} else if (style == 4 || style == 5) {
		float folds = style == 4 ? 3.0 : 2.0;
		float spiral = abs(sin(a * folds + r * 13.0 + phase * 8.0));
		float ripple = 1.0 - smoothstep(0.045, 0.12, abs(r - 0.8 + n * 0.09));
		mask = max(pow(spiral, 6.0) * (1.0 - smoothstep(0.55, 0.94, r)), ripple * 0.78);
		bright = max(ripple, pow(spiral, 18.0)) * 0.85;
	} else if (style == 6) {
		float bands = 1.0 - smoothstep(0.016, 0.035, abs(r - 0.77));
		bands += (1.0 - smoothstep(0.02, 0.045, abs(r - 0.93))) * step(-0.25, cos(a * 8.0));
		float glyph = abs(abs(p.x) + abs(p.y) - 0.53);
		bands += (1.0 - smoothstep(0.015, 0.047, glyph)) * (0.5 + n * 0.5);
		mask = bands;
		bright = bands * 0.7;
	} else if (style == 7) {
		float star = exp(-abs(p.x * p.y) * 19.0) * (1.0 - smoothstep(0.04, 0.85, r));
		mask = max(star, 1.0 - smoothstep(0.12, 0.34, r));
		bright = 1.0 - smoothstep(0.0, 0.45, r);
	} else if (style == 8) {
		float ember = r + n * 0.19;
		mask = (1.0 - smoothstep(0.36, 0.95, ember)) * (0.7 + n * 0.3);
		bright = 1.0 - smoothstep(0.06, 0.65, ember);
	} else if (style == 11) {
		float rim = smoothstep(0.93, 0.99, UV.y);
		float sides = 1.0 - smoothstep(0.006, 0.014, min(UV.x, 1.0 - UV.x));
		float teeth = step(0.6, cos(UV.x * 72.0)) * smoothstep(0.78, 0.82, UV.y);
		mask = 0.14 + 0.83 * max(max(rim, sides), teeth);
		bright = rim * phase;
	} else if (style == 12) {
		float border = smoothstep(0.88, 0.97, max(abs(p.x), abs(p.y)));
		float arrows = 1.0 - smoothstep(0.055, 0.12, abs(fract(UV.y * 4.0 - abs(p.x) * 0.42) - 0.5));
		mask = 0.13 + max(border * 0.85, arrows * 0.49);
		bright = border * phase;
	} else if (style == 9) {
		float waviness = n * 0.08 + sin(a * 5.0 + phase * 6.0) * 0.025;
		float wave = 1.0 - smoothstep(0.018, 0.086, abs(r - 0.83 + waviness));
		mask = max(wave, (1.0 - smoothstep(0.03, 0.09, abs(r - 0.66))) * 0.3);
		bright = wave * 0.82;
	}
	ALBEDO = mix(tint.rgb, core.rgb, clamp(bright, 0.0, 1.0));
	ALPHA = clamp(mask * tint.a * opacity, 0.0, 1.0);
}
