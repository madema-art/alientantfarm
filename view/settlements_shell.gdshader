shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform float phase;
uniform vec3 eye;
varying vec3 local;
varying vec3 position_world;
varying vec4 data;
varying vec3 pigment;
varying float edge;
void vertex() {
	data = INSTANCE_CUSTOM;
	local = VERTEX;
	float vitality = data.y;
	float gene = data.w;
	pigment = 0.16 + 0.84*clamp(abs(fract(data.z + vec3(0.0,0.667,0.333))*6.0-3.0)-1.0,0.0,1.0);
	float growth = data.x;
	float floor_y = UV2.x;
	float ceiling = UV2.y;
	float age = (VERTEX.y-floor_y)/max(0.1,ceiling-floor_y);
	edge = growth < 0.999 ? growth*1.11 - age : 1.0;
	// Structures built by different families vary in silhouette and twist.
	float tower = max(VERTEX.y-2.1,0.0);
	float twist = (gene-0.5)*tower + 0.04*sin(phase+gene*6.28)*tower;
	VERTEX.xz = mat2(vec2(cos(twist),sin(twist)),vec2(-sin(twist),cos(twist)))*VERTEX.xz;
	VERTEX.y += tower*(gene-0.5)*0.68;
	VERTEX.xz *= 0.92+0.16*gene;
	VERTEX.y -= max(VERTEX.y,0.0) * (1.0-vitality)*0.26;
	position_world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	if (edge < 0.0) { discard; }
	// Fade shell fragments near the lens, including when tracking under a roof.
	float visibility = smoothstep(0.75,2.35,length(position_world-eye));
	float noise = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(0.06711,0.00584))));
	if (noise >= visibility) { discard; }
	float patina = sin(local.y*116.0 + 6.0*sin(local.z*8.0 + local.x*4.0));
	float rib = 0.96 + 0.04*patina;
	float rim = pow(1.0-abs(dot(NORMAL,VIEW)),2.4);
	vec3 shell = COLOR.rgb * mix(vec3(1.0),pigment,UV.x);
	vec3 oxide = vec3(0.15,0.13,0.21)*(0.9+0.17*patina);
	float vitality = data.y;
	float pulse = 0.84 + 0.16*sin(phase*1.65+local.y*2.2+data.z*6.28);
	ALBEDO = mix(oxide,shell*0.82,rib*(0.27+0.73*vitality));
	SPECULAR = 0.34;
	ROUGHNESS = 0.36 + 0.42*(1.0-vitality);
	METALLIC = 0.14;
	EMISSION = shell*(UV.y*pulse*vitality+0.11) + 0.20*rim*pigment;
	EMISSION += vec3(1.0,0.74,0.38)*(1.0-smoothstep(0.0,0.085,edge));
}
