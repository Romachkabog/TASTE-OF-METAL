shader_type canvas_item;

// Polished titanium rim, dark glass insert and a recessed illuminated rail.
uniform vec2 size;
uniform bool selected;
uniform bool pressed;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

float bevel(vec2 p, vec2 extent, float cut) {
	vec2 gap = min(p, extent - p);
	float across = min(p.x + p.y, extent.x + extent.y - p.x - p.y);
	return min(min(gap.x, gap.y), (across - cut) * .707107);
}

void fragment() {
	vec2 p = local;
	float cut = size.x > 200. ? 12. : 7.;
	float edge = bevel(p, size, cut);
	vec2 q = p - vec2(1., pressed ? 5. : 1.);
	vec2 span = size - vec2(2., 6.);
	float face = bevel(q, span, cut-1.);
	vec2 uv = q / span;
	float axis = uv.x + uv.y*.085;
	float y = uv.y;
	vec3 ice = vec3(.23,.86,1.);
	vec3 rim = selected ? ice : vec3(.52,.68,.77);
	vec3 glass = mix(vec3(.045,.090,.145), vec3(.137,.209,.269), 1.-y);
	glass += .035*(1.-smoothstep(.42,.46,y));
	glass += .04*(smoothstep(.53,.535,axis)-smoothstep(.70,.705,axis));
	glass += .024*cos(axis*14.);
	if (selected) {
		glass = mix(vec3(.038,.37,.52),vec3(.01,.13,.245),uv.x*.8+y*.2) + glass*.32;
		glass += ice*(.15*exp(-q.x*.048) + .17*exp(-abs(face-2.)*.48));
	}
	if (size.x > 200.) {
		float rail = abs(q.x-13.);
		float led = 1.-smoothstep(1.,2.,rail);
		led *= smoothstep(7.,8.,q.y)*(1.-smoothstep(35.,36.,q.y));
		glass = mix(glass, selected ? vec3(.84,1.,1.) : vec3(.28,.50,.61), led);
		if (selected) glass += ice*.45*exp(-rail*.31);
		float angle = q.x+q.y*.5;
		if (angle>297. && angle<319.) glass += rim*.12*step(4.,mod(angle,6.));
	}
	vec3 shell = vec3(.022,.047,.07) + rim*.16*smoothstep(0.,2.,edge);
	vec3 color = mix(shell, rim*(.97-.55*y),smoothstep(-.5,.5,face));
	color = mix(color, glass, smoothstep(.7,1.7,face));
	if (pressed) color *= .76;
	COLOR = vec4(color, COLOR.a*smoothstep(-.5,.5,edge));
}
