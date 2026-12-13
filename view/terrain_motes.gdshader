shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float phase;
varying float flicker;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = phase * 0.44 + dot(p.xz,vec2(3.62,1.43));
	p += vec3(cos(t), sin(t*0.76)*0.38, sin(0.96*t));
	flicker = 0.54 + 0.46*sin(t*2.24);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p,1.0) + vec4(VERTEX,0.0));
}

void fragment() {
	vec2 radial = UV - 0.5;
	float d = dot(radial,radial);
	ALBEDO = COLOR.rgb * 1.6;
	ALPHA = flicker * (0.24*exp(-20.0*d) + exp(-315.0*d));
}
