shader_type canvas_item;
// The crescent of FxCrescent, in whole px. Turns: 0 ahead, -0.25 above; `gone` eats it from the tail.
uniform float size = 86.0;
uniform float reach = 74.0;
uniform float wide = 30.0;
uniform float notches = 12.0;
uniform float from = -0.62;
uniform float to = 0.05;
uniform float gone = 0.0;
uniform vec4 ramp[5] : source_color;

void fragment() {
	vec2 p = floor((UV - 0.5) * 2.0 * size) + 0.5;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU;
	turn -= step(to + 0.03, turn);
	float way = (turn - from) / (to - from);                  // 0 tail, 1 tip
	float left = clamp((way - gone) / (1.0 - min(gone, 0.99)), 0.0, 1.0);
	float thick = wide * (1.0 - gone) * pow(sin(PI * pow(left, 1.7)), 0.8);
	float deep = reach - r;                                   // px from its outer edge
	vec4 c = vec4(0.0);
	if (way > gone && way < 1.0) {
		if (deep >= 0.0 && deep < thick) {
			float k = deep / thick;
			c = k < 0.16 || deep < 1.5 ? ramp[4] : k < 0.36 ? ramp[3] : k < 0.74 ? ramp[2] : ramp[1];
			if (k > 0.45 && k < 0.5 && left > 0.3) { c = ramp[3]; }
		} else if (deep < 0.0 && deep > -2.0) {
			c = ramp[0];
		} else if (deep <= -2.0 && deep > -3.5) {
			c = ramp[4];
		}
		float n = turn * notches;
		float aside = abs(n - round(n)) / notches * TAU * r;      // px from the next notch
		if (notches > 0.0 && deep <= -2.0 && deep > -10.0 && aside < 2.6) {
			c = aside < 1.5 && deep > -9.0 ? ramp[4] : ramp[0];
		}
	}
	COLOR = c;
}
