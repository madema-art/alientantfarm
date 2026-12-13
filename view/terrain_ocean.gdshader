shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float phase;
uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
varying vec2 water;
varying vec3 sight;

void vertex() {
	vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	water = w.xz;
	sight = CAMERA_POSITION_WORLD - w;
}

void fragment() {
	vec2 p = water;
	float dist = length(p);
	float shore = 21.55 + 0.65*sin(p.x*0.77 + p.y*0.32) + 0.44*cos(p.y*0.91 - p.x*0.23) + 0.13*sin(2.2*p.y + p.x);
	float t = phase*0.025;
	float swell = texture(foam, p * 0.026 - vec2(0.3,0.7)*t).r;
	float rill = texture(foam, p * vec2(0.046,0.102) + vec2(0.46,0.98)*t + swell*0.05).r;
	float wind = texture(foam, p * vec2(0.15,0.48) - vec2(1.3,0.83)*t + rill*0.08).r;
	float wave = 0.42*swell + 0.34*rill + 0.24*wind;
	float ring = max(0.0,dist-shore-0.62);
	float arcs = sin(ring*4.0 + wave*11.0 + phase*1.15);
	float lace = (1.0-smoothstep(0.5,6.0,ring))*smoothstep(0.80,1.0,arcs) * smoothstep(0.23,0.77,rill);
	vec3 deep = vec3(0.045,0.095,0.22);
	vec3 lagoon = vec3(0.06,0.38,0.49);
	vec3 sea = mix(lagoon,deep,smoothstep(0.5,11.0,ring+wave*4.5));
	vec3 eye = normalize(sight);
	float fresnel = pow(1.0-clamp(eye.y+0.16*(wave-0.5),0.0,1.0), 3.1);
	vec3 color = mix(sea*(wave+0.54), vec3(0.42,0.56,0.82), fresnel);
	float glitter = smoothstep(0.70,0.82,wind) * smoothstep(0.46,0.74,rill);
	color += vec3(0.20,0.90,0.97) * (lace*0.75 + glitter*0.53);
	float haze = pow(smoothstep(12.0,96.0,length(sight.xz)),1.35);
	float sun = pow(max(0.0,dot(-eye,normalize(vec3(0.5,0.0,-1.0)))),20.0);
	vec3 horizon = vec3(0.65,0.46,0.67)+vec3(0.52,0.43,0.24)*sun;
	color += vec3(0.47,0.24,0.15) * sun * (wave + glitter + 0.24);
	ALBEDO = mix(color, horizon, haze * (0.86 + wind*0.14));
}
