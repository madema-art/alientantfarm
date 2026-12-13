shader_type sky;

float hash(vec2 p){
	vec3 p3 = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	p3 += dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float mist(vec2 p){
	vec2 u=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(u),hash(u+vec2(1,0)),f.x),mix(hash(u+vec2(0,1)),hash(u+1.),f.x),f.y);
}
void sky(){
	vec3 d=EYEDIR;
	float h=clamp(d.y,0.,1.);
	vec3 c=mix(vec3(.026,.043,.17),vec3(.22,.35,.56),exp(-h*4.));
	vec3 sun=normalize(vec3(.5,.07,-1.));
	float light=max(0.,dot(d,sun));
	float limb=exp(-abs(d.y)*8.);
	c=mix(c,vec3(.87,.58,.66)+vec3(.14,.2,.09)*light,limb);
	c+=vec3(1.,.55,.22)*(pow(light,24.)*.5+pow(light,670.));
	vec2 q=d.xz/(h+.16);
	float n=mist(q*3.)+.5*mist(q*7.)+.21*mist(q*16.);
	c+=smoothstep(.76,1.36,n)*vec3(.28,.22,.32)*exp(-h*3.);
	vec2 s=d.xy*270.+d.z*123.;
	float stars=step(.988,hash(floor(s)))*(1.-smoothstep(0.,.115,length(fract(s)-.5)))*smoothstep(.025,.32,h);
	// The orbit plane and the satellite share the same local frame.
	vec3 m=normalize(vec3(.29,.115,-1.));
	vec3 r=normalize(cross(m,vec3(0.,1.,0.)));
	vec2 p=vec2(dot(d,r),dot(d,cross(r,m)));
	p=mat2(vec2(.956,-.292),vec2(.292,.956))*p;
	if(dot(d,m)>.8){
		stars*=smoothstep(.106,.11,length(p));
		float a=length(p)/.107;
		float orbit=length(p*vec2(1.,5.8))/.107;
		float bands=mist(vec2(orbit*65.,0.))*.45+.48;
		float mask=smoothstep(1.4,1.54,orbit)*(1.-smoothstep(2.0,2.28,orbit))*(1.-.9*(1.-smoothstep(.0,.035,abs(orbit-1.84))));
		if(a<1.){
			vec3 v=vec3(p/.107,sqrt(1.-a*a));
			float stria=mist(vec2(v.y*18.+mist(v.xy*5.),1.));
			vec3 surface=mix(vec3(.42,.36,.62),vec3(.98,.74,.63),stria*.4+.6*smoothstep(-.6,.93,dot(v,normalize(vec3(1.,.3,-.1)))));
			c=mix(c,surface+pow(a,15.)*.24,.84*smoothstep(-.09,.22,h));
		}
		if(p.y<0.||a>1.){c=mix(c,vec3(1.,.84,.74),mask*bands);}
		c+=vec3(.24,.21,.2)*exp(-abs(a-1.)*28.);
	}
	COLOR=c+stars;
}
