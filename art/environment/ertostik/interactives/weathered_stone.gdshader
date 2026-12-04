shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 stone : source_color = vec4(0.31, 0.34, 0.33, 1.0);
uniform vec4 joint : source_color = vec4(0.18, 0.20, 0.19, 1.0);
uniform int biome = -1;
uniform bool natural = false;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 point) {
	vec2 cell = floor(point);
	vec2 fraction = fract(point);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), fraction.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + 1.0), fraction.x), fraction.y);
}

void fragment() {
	vec2 point = world_point.xz;
	vec2 courses = point * vec2(0.48, 0.66);
	courses.x += mod(floor(courses.y), 2.0) * 0.5;
	vec2 local = fract(courses);
	vec2 edge = min(local, 1.0 - local);
	float erosion = (grain(point * 8.0) - 0.5) * 0.025;
	float seam = min(edge.x, edge.y) + erosion;
	float surface = smoothstep(0.010, 0.043, seam);
	float bevel = smoothstep(0.026, 0.082, seam);
	float weathering = 0.88 + grain(point * 0.72) * 0.17 + grain(point * 12.0) * 0.09;
	float tone = 0.94 + hash21(floor(courses)) * 0.12;
	vec3 color = stone.rgb * tone * weathering * mix(0.91, 1.0, bevel);
	float stone_noise = grain(point * 1.15) * 0.32 + grain(point * 4.9) * 0.17;
	// Deposits sit in the seams of the stone. The solar inlay uses world coordinates at the summit.
	float band = grain(point*.37+vec2(1.5,2.5))*.65+grain(point*1.18)*.35;
	if (!natural) {
		if (biome==1) {
			float vein = 1.0-smoothstep(.012,.040,abs(band-.54));
			color = mix(color,vec3(.48,.245,.082),vein*.56);
		} else if (biome==2 || biome==0) {
			float damp = smoothstep(.44,.68,band)*(.45+.55*(1.0-bevel));
			color = mix(color,vec3(.072,.145,.106),damp*.80);
		} else if (biome==3) {
			float vein = 1.0-smoothstep(.004,.024,abs(band-.52));
			color = mix(color,vec3(.23,.11,.33),vein*.72);
		} else if (biome==4) {
			color *= .78+.32*smoothstep(.32,.69,band);
		} else if (biome==5) {
			vec2 v = point-vec2(0.0,.65);
			float r = length(v);
			float angle = atan(v.y,v.x);
			float ring = 1.0-smoothstep(.022,.054,min(abs(r-2.62),abs(r-2.32)));
			float ray = (1.0-smoothstep(.035,.110,abs(sin(angle*12.0))))*step(2.65,r)*(1.0-step(3.14,r));
			float lozenge = 1.0-smoothstep(.031,.075,abs(r-(1.66+.48*abs(cos(angle*6.0)))));
			color = mix(color,vec3(.58,.32,.115),max(max(ray,ring),lozenge)*(.60+.30*band));
		}
	}
	ALBEDO = natural ? stone.rgb * (0.48 + stone_noise) : mix(joint.rgb, color, surface);
	ROUGHNESS = natural ? 0.97 : mix(1.0, 0.76, surface);
	SPECULAR = 0.21;
}
