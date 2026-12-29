shader_type canvas_item;
// Still water: what is painted above its upper edge stands in it upside down, one step darker, in rows; the light lies on it as broken gold; a blow sends a ring.
// It answers with colours of the ramps only.
#include "stg_light.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D ramps : filter_nearest, repeat_disable;
uniform float line = 200.0;        // world px of the upper edge
uniform float deep = 26.0;         // px of it
uniform float squeeze = 2.8;       // so many rows of the room are one row of the water
uniform int darker = 1;
uniform float stroke = 6.0;        // so many px across are one, so that fine stone behind it does not become noise
uniform float hold = 1.0;          // how much it wavers
uniform int glitter = -1;          // the ramp of the light on it
uniform float clock = 0.0;
uniform vec3 drops[3];              // world x, the step it began, strength of the last three blows
uniform vec2 camera;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

ivec2 step_of(vec3 c) {
	ivec2 n = textureSize(ramps, 0);
	ivec2 best = ivec2(0);
	float least = 9.0;
	for (int r = 0; r < n.y; r++) {
		for (int s = 0; s < n.x; s++) {
			vec3 d = texelFetch(ramps, ivec2(s, r), 0).rgb - c;
			float far = dot(d, d);
			if (far < least - 0.00001) {
				least = far;
				best = ivec2(s, r);
			}
		}
	}
	return best;
}

float noise(float a, float b) {
	return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453);
}

void fragment() {
	vec2 here = floor(at);
	float row = here.y;
	float x = here.x + camera.x;
	float pair = floor(row * 0.5);
	float slow = floor(clock / 9.0);
	float by = floor(sin(pair * 2.1 + slow * 0.21) * hold * (1.0 + row / 12.0) * 1.5 + 0.5);
	// a ring runs over it from the nearer edge, flat as we see it: a bright crest, a dark trough behind, and a second one, weaker
	int wave = 0;
	for (int i = 0; i < 3; i++) {
		float age = clock - drops[i].y;
		float life = 50.0 * min(drops[i].z, 1.0) + 30.0 * drops[i].z;
		if (drops[i].z > 0.0 && age < life) {
			float e = length(vec2(x - drops[i].x, (deep - row) * 4.0)) - age * 1.7 - 6.0;
			float thick = 4.0 * drops[i].z * (1.0 - age / life) + 1.0;
			wave += abs(e) < thick ? 2 : (abs(e + thick * 2.0) < thick ? -1 : (abs(e + 18.0) < thick * 0.6 ? 1 : 0));
		}
	}
	vec2 from = vec2(floor((x + by) / stroke) * stroke + floor(stroke * 0.5) - camera.x, line - camera.y - 1.0 - floor(pair * 2.0 * squeeze));
	from.x = clamp(from.x, 0.0, 1.0 / SCREEN_PIXEL_SIZE.x - 1.0);
	from.y = max(from.y, 0.0);
	ivec2 s = step_of(texture(screen, (from + 0.5) * SCREEN_PIXEL_SIZE).rgb);
	s.x = max(s.x - darker - (mod(row, 6.0) == 4.0 ? 1 : 0), 0);
	if (s.y > 0 && s.x == 0) {
		s = ivec2(1, 0);
	}
	if (wave != 0 && s.y == 0) {
		s.x = clamp(s.x + wave, 0, 8);
	}
	if (row == 0.0 && s.y == 0 && deep > 10.0) {
		s.x = max(s.x, 5 - dark(abs(x + air.x - light_air.x)));
	}
	float bright = power;
	if (glitter >= 0 && bright > 0.3) {
		float k = noise(pair, 3.0 + mod(floor((clock + pair * 7.0) / 24.0), 7.0));   // each row in its own time
		float mid = light_air.x - air.x + (noise(pair, 1.0) - 0.5) * 14.0 + by;
		float half_ = 30.0 * k * min(bright, 1.3) * (0.6 + row / 40.0);
		float from_mid = abs(x - mid);
		if (from_mid < half_) {
			s = ivec2(max((from_mid > half_ - 3.0 ? 2 : (k > 0.8 ? 4 : 3)) - (power < 1.0 ? int(ceil((1.0 - power) * (1.0 - power) * 6.0)) : 0), 0), glitter);
		}
	}
	COLOR = vec4(texelFetch(ramps, s, 0).rgb, 1.0);
}
