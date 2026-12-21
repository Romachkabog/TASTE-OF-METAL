shader_type canvas_item;

// Both the raised menu plates and the thinner console controls use the same steel.
uniform sampler2D steel : source_color, repeat_enable, filter_linear;
uniform sampler2D oxide : source_color, repeat_enable, filter_linear;
uniform vec2 size = vec2(401., 50.);
uniform bool plate;
uniform bool panel;
uniform bool selected;
uniform bool pressed;
uniform float seed;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

float edge(vec2 p, vec2 extent) {
	vec2 d = min(p, extent - p);
	return min(min(d.x, d.y), (d.x + d.y - 3.) * .7071);
}

void fragment() {
	// Leave glyph atlases and icons on the button untouched.
	if (plate || TEXTURE_PIXEL_SIZE.x > .99) {
		vec2 p = local;
		vec2 dim = max(size, vec2(4.));
		vec2 tc = (p + seed * vec2(89., 61.)) / 733.;
		vec3 sample_a = texture(steel, tc).rgb;
		vec3 sample_b = texture(oxide, tc * 1.6).rgb;
		float texture_value = dot(sample_a, vec3(.3,.5,.2)) - .33;
		float dirt = dot(sample_b, vec3(.25,.55,.2)) - .29;
		float wear = texture_value * .72 + dirt * .35;
		float a = COLOR.a;
		vec3 c = COLOR.rgb;
		if (plate) {
			vec2 s = dim - vec2(2.,6.);
			vec2 u = p - vec2(1., pressed ? 5. : 1.);
			float d = edge(u,s);
			vec2 v = min(u,s-u);
			float y = u.y/s.y;
			float light = (u.y < s.y*.5 ? 1. : -.85) * (v.x < v.y ? .4 : 1.);
			float relief = 1.-smoothstep(0.,2.7,d);
			float rust = clamp((sample_b.r-sample_b.b)*.65,0.,.24);
			c = vec3(.146,.159,.163) + (.5-y)*.065 + wear*.79;
			c += vec3(.23,.05,-.13)*rust;
			if (selected) {
				c += vec3(.12,.054,.012);
				if (u.x < 5.) c = vec3(.94,.39,.09) + wear;
			}
			c += relief * light * (.19 + wear);
			if (d < 0.) c = vec3(.039,.042,.044) + wear*.21;
			if (pressed) c *= .71;
			a *= smoothstep(-.5,.5,edge(p,dim));
		} else {
			vec2 v = min(p,dim-p);
			float d = min(v.x,v.y);
			float bevel = 1. - smoothstep(.2,2.4,d);
			float lip = (v.x < v.y ? .35 : 1.) * (p.y < dim.y*.5 ? 1. : -.82);
			if (panel) {
				c += .16*wear + .08*bevel*lip;
			} else {
				float k = dim.y < 39. ? .24 : .43;
				if (dim.y > 60.) k = .18;
				c += (wear + .06*(.5-p.y/dim.y)) * k;
				c += bevel * lip * (pressed ? -.13 : .16);
				if (pressed) c *= .78;
			}
		}
		COLOR=vec4(clamp(c,.018,1.), a);
	}
}
