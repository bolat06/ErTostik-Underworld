shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 depth_ink : source_color = vec4(.01,.03,.05,1.0);
uniform vec4 haze_ink : source_color = vec4(.05,.13,.17,1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float h(vec2 p) { return fract(sin(dot(p,vec2(37.831,113.5)))*43758.5453); }
float shade(vec2 p) {
	vec2 a=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(h(a),h(a+vec2(1.,0.)),f.x),mix(h(a+vec2(0.,1.)),h(a+vec2(1.,1.)),f.x),f.y);
}
void fragment() {
	vec2 p=world.xz;
	float loft=shade(p*.115+vec2(TIME*.018,TIME*.007))*.72+shade(p*.47-vec2(TIME*.011,0.))*.28;
	float ridges=abs(sin(p.x*.21+p.y*.084+loft*2.2));
	ALBEDO=mix(depth_ink.rgb,haze_ink.rgb,smoothstep(.30,.84,loft)*(.64+.18*ridges));
}
