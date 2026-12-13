shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform float phase;
uniform float season;
uniform bool intertidal = false;
uniform sampler2D tides : repeat_disable, filter_linear;
uniform bool understory = false;
varying float shimmer;
varying vec3 obj;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	obj = VERTEX;
	float wind = phase * 1.45 + dot(pos.xz, vec2(0.75,0.42));
	float flutter = sin(wind) + 0.3 * sin(2.6*wind + pos.y*0.62);
	VERTEX.xz += vec2(flutter, cos(wind*0.89)) * UV.y;
	shimmer = 0.88 + 0.16*sin(phase*1.8 + pos.x*1.92 + pos.z);
	if (understory) {
		float fade = smoothstep(11.0,26.0,length(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz));
		VERTEX.y -= 0.42*fade;
		vec3 energy = textureLod(tides,pos.xz/48.0+0.5,0.0).rgb;
		COLOR.rgb *= vec3(1.0) + energy.r*vec3(1.4,0.18,-0.3) + energy.b*vec3(0.0,-0.5,0.3);
		VERTEX.y *= 1.0 - energy.b*0.47;
	} else if (intertidal) {
		// Gently fold away foreground colonies between the camera and the shoal.
		vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		vec3 target = MODEL_MATRIX[3].xyz;
		vec3 delta = target - eye;
		float clearance = length(cross(delta,MAIN_CAM_INV_VIEW_MATRIX[2].xyz));
		float front = smoothstep(-0.5,1.1,length(eye.xz)-length(target.xz));
		float fold = front * (1.0-smoothstep(0.7,4.7,clearance)) * (1.0-smoothstep(2.5,8.0,eye.y));
		VERTEX.y -= fold * (max(VERTEX.y,0.0)+0.5);
	}
}

void fragment() {
	vec3 hue = COLOR.rgb * mix(vec3(0.88,0.95,1.0), vec3(1.07,1.0,0.84),season);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	if (understory) {
		if (!FRONT_FACING) { NORMAL = -NORMAL; }
		SPECULAR = 0.06;
		ROUGHNESS = 0.86;
	} else {
		float stria = sin(83.0*obj.y + 8.0*cos(4.0*obj.x+obj.z*7.0));
		hue *= 0.965 + 0.035 * stria;
		ROUGHNESS = 0.52;
		SPECULAR = 0.28;
	}

	ALBEDO = hue;
	EMISSION = hue * (UV.x*shimmer + rim*rim*0.12 + 0.07);
}
