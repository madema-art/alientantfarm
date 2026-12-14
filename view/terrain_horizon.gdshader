shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
varying vec3 sight;
varying float altitude;
uniform float phase;

void vertex() {
	vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	altitude = w.y+1.35;
	sight = CAMERA_POSITION_WORLD - w;
}
void fragment() {
	vec3 eye = normalize(sight);
	float sun = pow(max(0.0,dot(-eye,normalize(vec3(0.5,0.0,-1.0)))),20.0);
	vec3 haze = vec3(0.65,0.46,0.67)+vec3(0.52,0.43,0.24)*sun;
	float light = dot(NORMAL,vec3(0.5,0.6,0.4));
	vec3 basalt = vec3(0.15,0.18,0.41)+light*0.08+sun*vec3(0.27,0.075,0.05);
	float depth = smoothstep(58.0,170.0,length(sight));
	float veil = smoothstep(-1.1,6.0,altitude);
	ALBEDO = mix(haze,basalt,(1.0-depth*0.75)*veil);
}
