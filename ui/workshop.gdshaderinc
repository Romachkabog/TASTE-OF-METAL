// Workshop.Site. Set once for every canvas, including replay subviewports.
// Keep the two fighter colours, warning red and condition indicators independent.
global uniform int workshop_style;

bool primary_ink(vec3 c) {
	return c.r > .76 && c.g > .455 && c.g < .72 && c.b < .46 && c.b > .19
		&& abs(c.r - c.g) > .21 && c.g - c.b > .16 && c.g - c.b < .4;
}

vec3 workshop_ink(vec3 c) {
	if (workshop_style == 0) return c;
	bool lab = workshop_style == 2;
	if (primary_ink(c)) {
		return lab ? vec3(.38,.89,1.) : vec3(1.,.52,.36);
	}
	if (c.r < .40 && c.r > .025 && c.g < .39 && c.b < .45) {
		if (c.r > c.g * 1.24 && c.r > .18) {
			return lab ? vec3(.045,.235,.32) : vec3(.42,.075,.052);
		}
		float l = dot(c,vec3(.3,.55,.15));
		if (c.g > c.r * 1.43 && c.g > .17) {
			return lab ? l*vec3(.4,1.22,1.52) : l*vec3(1.44,1.07,.72);
		}
		return lab ? l*vec3(.43,.88,1.34) : l*vec3(1.1,.94,.87);
	}
	if (c.r > .82 && c.g > .82 && c.b > .78) {
		return lab ? vec3(.886,.96,1.) : vec3(.976,.92,.82);
	}
	if (c.g > .8 && c.b > .68 && c.r < .56) {
		return lab ? vec3(.43,.99,.86) : vec3(.68,.92,.75);
	}
	return c;
}
