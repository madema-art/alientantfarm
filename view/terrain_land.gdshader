shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contact : repeat_disable, filter_linear_mipmap;
uniform sampler2D tides : repeat_disable, filter_linear;
uniform float phase;
uniform float season;
varying float elevation;

void vertex() {
	elevation = VERTEX.y;
}

void fragment() {
	vec2 p = UV;
	float clouds = texture(grain, p*0.058).r;
	float moss = texture(grain, p*0.19+clouds*0.075).r;
	float dust = texture(grain, p*0.62).r;
	float fiber = texture(grain, p*2.4).r;
	float dune = elevation*0.54 + clouds*0.56 + moss*0.28 + dust*0.16;
	vec3 earth = mix(vec3(0.062,0.118,0.237), vec3(0.064,0.273,0.313), smoothstep(0.14,0.55,dune));
	earth = mix(earth, vec3(0.23,0.42,0.34), smoothstep(0.54,0.93,dune));
	earth = mix(earth, vec3(0.235,0.187,0.382), smoothstep(0.65,0.86,moss));
	float line = 0.5 + 0.5 * cos(29.0 * (elevation*0.54 + clouds*0.56 + moss*0.12) + moss*4.0);
	float edge = smoothstep(0.86,1.0,line) * smoothstep(0.28,0.7,clouds) * (1.0 - smoothstep(0.3,0.58,dune));
	float pulse = sin(phase * 0.45 + p.x * 0.37);
	vec3 vein = vec3(0.21,0.83,0.80)*edge;
	float ao = texture(contact,p/48.0+0.5).r;
	earth *= mix(vec3(0.81,0.92,1.11),vec3(1.15,1.04,0.85),season);
	earth *= mix(vec3(0.28,0.32,0.54),vec3(1.0),ao);
	vec3 energy = texture(tides,p/48.0+0.5).rgb;
	earth = mix(earth, vec3(0.54,0.35,0.15)*ao, energy.r*0.85);
	earth = mix(earth, vec3(0.09,0.048,0.245)*ao, energy.b*0.96);
	vein += vec3(0.35,0.25,0.45)*energy.b*edge;
	ALBEDO = earth * (0.59 + dust*0.36 + fiber*0.42) + vein*0.31;
	EMISSION = earth*0.13 + vein*(0.19 + pulse*0.092);
	ROUGHNESS = 0.82 - edge*0.43;
	SPECULAR = 0.31;
}
