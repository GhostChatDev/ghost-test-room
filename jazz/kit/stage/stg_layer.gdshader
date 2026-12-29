shader_type canvas_item;
// A layer of a room: steps of ramps out of a picture, brighter or darker by the light, then colours. No colour that is not in a ramp.
#include "stg_light.gdshaderinc"
uniform sampler2D art : filter_nearest, repeat_disable;
uniform sampler2D ramps : filter_nearest, repeat_disable;     // a row a ramp, 16 px wide
uniform vec2 size;                 // of the picture
uniform vec2 shift;                // px of the layer in the upper left corner
uniform vec2 camera;               // the same corner in the world
uniform bool wraps = false;
uniform bool takes_glow = true;
uniform bool takes_ray = true;
uniform int top = 8;
uniform int low = -2;
uniform float warm = 118.0;        // px round the light, outside it the "away" tones are shown
uniform vec4 pool = vec4(0.0);     // see StgLight.in_pool: x, every, half, spring
uniform vec4 pool_more = vec4(0.0);  // base, k, sharp, reach; reach 0: none
uniform vec4 pulse = vec4(0.0);    // world place, px, steps: the answer of the room to a blow
uniform float zoom = 0.0;          // above 0: this is the picture of the light itself, turned with it
uniform vec2 middle;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

bool in_pool(vec2 p) {
	vec2 q = light + (p - light) * pool_more.y;
	float x = abs(mod(q.x - pool.x + pool.y * 0.5, pool.y) - pool.y * 0.5);
	if (q.y >= pool_more.x) {
		return false;
	}
	if (q.y >= pool.w) {
		return x < pool.z;
	}
	float r = pool.z * pool_more.z;
	return length(vec2(x + r - pool.z, q.y - pool.w)) < r;
}

void fragment() {
	vec2 here = floor(at) + 0.5;
	vec2 p = here + shift;
	vec2 world = here + camera;
	vec2 place = p;
	if (zoom > 0.0) {
		vec2 d = p - light;
		float c = cos(light_angle);
		float s = sin(light_angle);
		place = floor((vec2(d.x * c - d.y * s, d.x * s + d.y * c)) * zoom + middle) + 0.5;
		if (any(lessThan(place, vec2(0.0))) || any(greaterThan(place, size))) {
			discard;
		}
	} else if (wraps) {
		place.x = mod(place.x, size.x);
	}
	place = clamp(place, vec2(0.5), size - 0.5);
	vec3 tones = texture(art, place / size).rgb;
	float d = cell_distance(p, light);
	int number = int((light.x < p.x ? tones.r : tones.g) * 255.0 + 0.5);
	if (tones.b < 0.999 && d >= warm * power) {
		number = int(tones.b * 255.0 + 0.5);
	}
	if (number == 255) {
		discard;
	}
	int ramp = number / 16;
	int s = number - ramp * 16;
	int add = takes_glow ? ring_of(d) : 0;
	if (ramp > 0) {
		add = min(add, 0);
	} else {
		if (takes_ray && in_ray(world)) {
			add += 1;
		}
		if (pool_more.w > 0.0 && d < pool_more.w * power && in_pool(p)) {
			add += 1;
		}
		if (pulse.w > 0.0 && cell_distance(world, pulse.xy) < pulse.z) {
			add += int(pulse.w);
		}
	}
	add = max(add, low);
	if (s <= 1) {
		add = 0;
	} else if (add > 0) {
		add = s <= 6 ? clamp(add, 0, max(top - s, 0)) : 0;
	}
	s += add - (zoom > 0.0 && power < 1.0 ? int(ceil((1.0 - power) * (1.0 - power) * 6.0)) : dark(d));
	if (s < 0) {
		ramp = 0;
		s = 0;
	}
	COLOR = vec4(texelFetch(ramps, ivec2(s, ramp), 0).rgb, 1.0);
}
