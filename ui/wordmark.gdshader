shader_type canvas_item;
uniform bool gym;
varying vec2 pos;
void vertex(){
	pos=VERTEX;
}
void fragment(){
	vec4 ink=COLOR;
	float y=pos.y<110.? (pos.y-46.)/58. : (pos.y-114.)/82.;
	float grain=fract(52.982*fract(dot(floor(pos),vec2(.06711,.005837))));
	float shine=.88+.094*cos(6.28*y)-.22*smoothstep(.39,.45,y)+.13*smoothstep(.49,.85,y);
	shine+=.085*cos(pos.x*.047+pos.y*.018)+.09*(grain-.5);
	if (gym) {
		if (ink.b > .75 && ink.r > .75) {
			ink.rgb = vec3(.98,.92,.81);
		} else if (ink.r < .7) {
			ink.rgb *= vec3(.64,.30,.24);
		}
		float fleck = fract(52.982*fract(dot(floor(pos/3.),vec2(.06711,.005837))));
		ink.rgb *= 1. - .10*grain - .63*smoothstep(1.69,1.94,grain+fleck);
	} else if(ink.b>.75 && ink.r>.75) ink.rgb=vec3(.96,.985,1.)*shine;
	COLOR=ink;
}
