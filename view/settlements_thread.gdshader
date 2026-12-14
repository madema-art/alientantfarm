shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float phase;
void fragment() {
	float braid = 0.48*sin(UV.x*5.0);
	float width = min(abs(UV.y+braid),abs(UV.y-braid));
	float wire = 1.0-smoothstep(0.05,0.25,width);
	float message = pow(0.5+0.5*cos(phase*2.3+UV.x*1.6),16.0);
	float halo = 1.0-smoothstep(0.0,1.0,abs(UV.y));
	ALBEDO = mix(COLOR.rgb,vec3(1.0,0.79,0.38),0.38+0.60*message);
	ALPHA = (0.23+0.6*message)*wire + halo*(0.13+0.34*message);
}
