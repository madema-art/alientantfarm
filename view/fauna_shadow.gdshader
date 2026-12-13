shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
void fragment() {
	ALBEDO = vec3(.012,.021,.079);
	ALPHA = .52*(1.-smoothstep(.08,.5,length(UV-.5)));
}
