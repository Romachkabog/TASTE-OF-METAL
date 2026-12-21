shader_type canvas_item;

uniform bool selected;
uniform bool pressed;
uniform float seed;
uniform vec2 size = vec2(401.,50.);

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

float swarf(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(grain(i),grain(i+vec2(1.,0.)),f.x),
	           mix(grain(i+vec2(0.,1.)),grain(i+1.),f.x),f.y);
}

// Chamfered blank. The bottom edge has a separate vertical wall.
float edge(vec2 p,vec2 s) {
	vec2 d=min(p,s-p);
	return min(min(d.x,d.y), (d.x+d.y-5.)*.7071);
}

void fragment() {
	vec2 p=UV*size;
	vec2 s=size-vec2(4.,7.);
	vec2 u=p-vec2(2.,pressed ? 5.:1.);
	float wall=edge(p-vec2(2.,5.),s);
	float d=edge(u,s);
	float y=u.y/s.y;
	vec2 q=u+vec2(seed*114.,seed*59.);
	float dust=grain(floor(q))-.5;
	float brush=swarf(q*vec2(.031,1.))-.5;
	float cloud=swarf(q*.068)-.5;
	float scars=swarf(vec2(q.x*.026,(q.y+q.x*.47)*.98));
	float wear=brush*.075+dust*.086+cloud*.072;
	float sheen=pow(max(0.,cos(q.x*.021+y*.43)),8.);
	vec3 steel=vec3(.217,.238,.253)+.085*(1.-y)+.048*sheen-.06*smoothstep(.35,.68,y);
	vec3 orange=vec3(.93,.364,.047)+vec3(.16,.18,.045)*(1.-y)+.042*sheen;
	vec3 face=selected?orange:steel;
	if (selected && size.x > 300. && u.x > s.x-55. && u.x<s.x-14.) {
		float stripe=mod(u.x+u.y*.42,14.);
		face*=stripe < 6. ? .76 : 1.;
	}
	vec2 norm=vec2(edge(u+vec2(.5,0.),s)-edge(u-vec2(.5,0.),s),
	               edge(u+vec2(0.,.5),s)-edge(u-vec2(0.,.5),s));
	float light=dot(norm,vec2(.52,.86));
	float scratch=smoothstep(.87,.97,scars);
	float chip=smoothstep(.7,.92,cloud+.5+dust*.32+brush*.5-d*.042);
	face=mix(face,vec3(.64,.62,.56),max(chip,scratch*.62));
	face+=wear+.025*sin(q.y*3.1);
	if(d < 3.2) {
		face+=light*.27 + .05 + wear;
		if (d<1.1) face+=.19;
	}
	if (pressed) face*=.73;
	vec3 side=vec3(.092,.10,.11)+wear*.42;
	if (selected) side=vec3(.41,.14,.026)+wear*.55;
	if (wall < 1.) side*=.52;
	vec3 base=mix(vec3(.026,.026,.03),side,smoothstep(-.4,.4,wall));
	vec3 result=mix(base,face,smoothstep(-.4,.4,d));
	float rim=edge(p,size);
	COLOR=vec4(result,smoothstep(-.55,.55,rim));
}
