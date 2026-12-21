shader_type canvas_item;

// Painted steel cut like a ticket. Keep the heavy wear outside the lettering.
uniform sampler2D steel : source_color, repeat_enable, filter_linear;
uniform sampler2D oxide : source_color, repeat_enable, filter_linear;
uniform vec2 size;
uniform bool selected;
uniform bool pressed;
uniform float seed;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

float noise_at(vec2 p) {
	return fract(52.982 * fract(dot(floor(p), vec2(.06711, .005837))));
}

void fragment() {
	vec2 extent = size - vec2(0., 5.);
	vec2 p = local - vec2(0., pressed ? 4. : 0.);
	vec2 uv = (p + seed * vec2(107., 73.)) / 610.;
	float grain = noise_at(p + seed);
	float grit = texture(steel, uv).g - .33;
	float chips = texture(oxide, uv * 1.8).g;
	float wear = grit + .5 * (chips - .29) + .08 * (grain - .5);
	bool ticket = size.x > 200.;
	float split = extent.x - 96.;
	vec2 gap = min(p, extent - p);
	float edge = min(gap.x, gap.y);
	if (ticket) {
		edge = min(edge, length(vec2(p.x - split, gap.y)) - 5.);
	}
	float rough = wear * 2. + .46 * (grain - .5);
	float d = edge + rough;
	vec3 red = vec3(.73,.089,.059);
	vec3 cream = vec3(.965,.889,.76);
	vec3 bg = vec3(.126,.116,.118);
	vec3 paint = selected ? red : bg;
	if (ticket) {
		if (p.x < 18.) {
			float stripe = step(8.,mod(p.y + p.x*.72, 16.));
			paint = mix(vec3(.051), selected ? cream : red, stripe);
		}
		if (p.x > split) {
			paint = selected ? cream : vec3(.19,.168,.157);
		}
		if (abs(p.x - split) < 1. && mod(p.y,6.) < 3.) {
			paint = vec3(.035);
		}
		// Ink dots fall away into the solid text area.
		float fade = smoothstep(split - 70., split, p.x);
		if (p.x < split && length(mod(p, 4.) - 2.) < 1.2) {
			paint *= 1. - .36 * fade;
		}
	} else if (p.y > extent.y - 4.) {
		paint = selected ? cream : red;
	}
	float rim = 1. - smoothstep(.5, 6., d);
	paint += wear * (.51 + rim*.65) + .025 * (1.-p.y/extent.y);
	float scuff = smoothstep(.46, .62, chips + grain*.06 + rim*.18);
	paint = mix(paint, vec3(.42,.39,.35) + grit, scuff*.82);
	if (d < 1.2) paint += p.y < extent.y*.5 ? .16 : -.10;
	if (pressed) paint *= .8;
	vec3 base = vec3(.045,.037,.032) + wear*.24;
	float mask = smoothstep(-.5,.5,d);
	float shadow = step(0.,edge + rough + 4.) * step(extent.y, p.y);
	COLOR = vec4(mix(base, paint, mask), COLOR.a * max(mask,shadow*.8));
}
