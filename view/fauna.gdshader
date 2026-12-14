shader_type spatial;
render_mode specular_schlick_ggx, diffuse_burley;

uniform float clock;
varying flat vec4 genes;
varying flat vec3 tint;
varying flat float thermal;
varying flat float signal_light;
varying vec3 anatomy;

const int SKIN = 0;
const int EYE = 1;
const int LID = 2;
const int FIN = 3;
const int WHISKER = 4;
const int LANTERN = 5;
const int FRILL = 6;
const int PADDLE = 7;
const int MOUTH = 8;
const int STREAMER = 9;
const int FIBRE = 10;

vec3 pigment(float hue) {
	return 0.54 + 0.43*cos(TAU*(hue + vec3(0.,.68,.34)));
}

void vertex() {
	genes = INSTANCE_CUSTOM;
	bool carrying = genes.w>1.5;
	if (carrying) { genes.w -= 2.0; }
	float reach = floor(genes.x)/16.0;
	float voice = floor(genes.z)/16.0;
	genes.xz = fract(genes.xz);
	tint = COLOR.rgb;
	thermal = COLOR.a;
	float phase = genes.z*TAU;
	float pace = genes.y;
	float breath = sin(clock*3.5 + phase);
	float beats = clock*6. + phase;
	float swing = clock*4.8 + phase*1.6;
	float side = UV2.y;
	float t = UV.x;
	float z = VERTEX.z;
	int tissue = int(round(UV2.x));
	anatomy = VERTEX;
	signal_light = genes.w > 0.7 ? pow(0.5 + 0.5*sin(clock*8.+phase),3.) : .0;
	if (tissue == PADDLE || tissue == FIN) {
		VERTEX.x *= 1.0+(reach-0.5)*0.36*t;
	}
	if (tissue == WHISKER || tissue == LANTERN) {
		VERTEX.y += (voice-0.5)*0.24*smoothstep(0.11,0.50,VERTEX.y);
	}
	if (tissue == FIN || tissue == FRILL) {
		float flap = tissue == FIN ? sin(beats-3.*t) : sin(swing-2.*t);
		VERTEX.x *= 1. + (thermal-.5)*.35*t;
		float angle = (flap * (.22 + pace*.67) + .28*signal_light) * t * side;
		mat2 rot = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		VERTEX.xy = rot * (VERTEX.xy - vec2(.21*side,.03)) + vec2(.21*side,.03);
		NORMAL.xy = rot * NORMAL.xy;
	} else if (tissue == WHISKER || tissue == LANTERN) {
		VERTEX.x += .048*sin(swing+side) * smoothstep(.22,.46,VERTEX.y);
	} else if (tissue == PADDLE) {
		float row = beats + step(.0,z-.21*t)*PI;
		if (carrying) {
			VERTEX.z -= 0.19*t;
		} else {
			VERTEX.z += .09*cos(row) * t * pace;
			VERTEX.y += .086*sin(row) * t;
		}
	} else if (tissue == EYE || tissue == LID) {
		float blink = smoothstep(.016,.121,abs(fract(clock*.214+genes.z)-.5)*4.67);
		VERTEX.y = mix(.039,VERTEX.y, .065+.935*blink);
	}
	float nose = 1.-smoothstep(-.35,.29,z);
	float feed = genes.w <= .5 ? genes.w*2. : .0;
	VERTEX.y += feed * nose * (.067*sin(beats)-.179);
	VERTEX.y += breath*.049*(1.-pace*.6) + .035*sin(swing-z*5.);
	float tail = smoothstep(.01,1.24,z);
	float wave = sin(beats-z*5.4);
	VERTEX.x += (.128+.227*pace)*tail*wave;
	VERTEX.y += .083*tail*sin(swing-z*4.);
	if (tissue==FIBRE && !carrying) { VERTEX = vec3(0.0); }
}

void fragment() {
	int tissue = int(round(UV2.x));
	float t = UV.x;
	float a = UV.y*TAU;
	vec3 ice = vec3(.88,.99,1.);
	vec3 pearl = vec3(1.,.91,.72);
	vec3 ink = vec3(.043,.045,.127);
	vec3 light = pigment(genes.x+.36);
	float rim = pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	vec3 color = tint;
	vec3 glow = vec3(.0);
	float roughness = .39;
	if (tissue == SKIN) {
		float elevation = sin(a);
		float pattern = t*(7. + floor(thermal*5.)) - elevation*.32 + .037*cos(elevation*19.);
		float band = abs(fract(pattern)-.5);
		float back = smoothstep(.27,.42,t)*smoothstep(-.38,.66,elevation);
		float stripes = smoothstep(.27,.334,band)*back;
		color = mix(color,ink,stripes*.68);
		color = mix(color,pearl,.75*smoothstep(.11,.49,band)*back*(1.-stripes));
		color = mix(color,tint*.32+pearl*.74,1.-smoothstep(-.47,-.18,elevation+.07*sin(35.*t)));
		float spots = length(vec2((fract(pattern)-.5)*1.3, (elevation-.26+.11*sin(38.*t))*1.7));
		float dots = 1.-smoothstep(.115,.183,spots);
		dots *= smoothstep(.201,.264,t)*(1.-smoothstep(.73,.87,t));
		color = mix(color,light,dots);
		glow += light * dots * (.5+signal_light);
		float crown = abs(anatomy.x) - .106 + .044*cos(t*47.);
		float brow = (1.-smoothstep(.010,.019,abs(crown))) * smoothstep(.104,.169,anatomy.y) * (1.-smoothstep(.323,.399,t));
		color = mix(color,pearl,brow);
		glow += brow*pearl*.3;
		// Fine flecks lie between the broader bands of pigment.
		vec2 uv = vec2(t*62.,UV.y*51.);
		uv.x += .5*mod(floor(uv.y),2.);
		float scatter = 1.-smoothstep(.08,.192,length(fract(uv)-.5));
		color += scatter*.17*back*(1.-smoothstep(.14,.4,length(fwidth(uv))));
	} else if (tissue == EYE) {
		vec2 eye = vec2(sin(a),cos(a))*sin(t*PI);
		float r = length(eye);
		float iris = smoothstep(.414,.53,r)*(1.-smoothstep(.693,.829,r));
		color = mix(ink*.26,light,iris*(.61-eye.y*.43));
		float spark = 1.-smoothstep(.151,.21,length(eye-vec2(.216,.315)));
		spark += 1.-smoothstep(.056,.091,length(eye+vec2(.174,.327)));
		glow = vec3(spark) + iris*light*.34 + vec3(.04,.106,.21)*max(.0,eye.y);
		roughness = .21;
	} else if (tissue == LID) {
		color = mix(tint,pearl,.72);
	} else if (tissue == FIBRE) {
		color = mix(vec3(1.0,0.34,0.04),pearl,0.5+0.45*cos(6.0*a+12.0*t));
		glow = color*(0.36+pow(abs(t*2.0-1.0),3.0));
	} else if (tissue == MOUTH) {
		color = ink;
	} else if (tissue == LANTERN) {
		color = mix(light,ice,.56);
		glow = color * (.79+signal_light);
	} else if (tissue == WHISKER) {
		color = mix(ink,light,t);
		glow = .5*t*light;
	} else {
		float rib = 14.*cos(a)+t*5.;
		float vein = mix(abs(sin(rib)),.6,smoothstep(.15,2.,fwidth(rib)));
		float edge = smoothstep(.84,.95,abs(cos(a)));
		color = mix(tint,light,smoothstep(.27,.97,t));
		color = mix(color,ink,.29*vein+.23*(1.-t));
		color = mix(color,pearl,edge*.76);
		glow = (.33*t + .36*edge)*color;
		if (tissue == FRILL || tissue == STREAMER) {
			float tip = smoothstep(.67,.86,t);
			color = mix(color,light+pearl*.48,tip);
			glow += color * tip * (.53+signal_light);
		}
	}
	ALBEDO = color*.77;
	EMISSION = glow + color*.115 + rim * mix(light,ice,.46)*.24;
	ROUGHNESS = roughness;
}
