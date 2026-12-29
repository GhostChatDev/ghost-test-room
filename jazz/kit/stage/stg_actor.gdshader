shader_type canvas_item;
// The light of the room on an actor: three calm shades, never a new colour between them, and an edge that shines on the side of the light.
#include "stg_light.gdshaderinc"
uniform vec3 in_shade : source_color = vec3(0.82, 0.83, 0.95);
uniform vec3 far_off : source_color = vec3(0.67, 0.69, 0.88);
uniform vec3 edge : source_color = vec3(0.98, 0.90, 0.71);
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 here = floor(world) + 0.5;
	float d = cell_distance(here + air, light_air);
	bool ray = in_ray(here);
	int ring = ring_of(d) + (ray ? 1 : 0) - dark(d);
	vec4 c = COLOR;
	vec2 to = light_air - here - air;
	vec2 way = vec2(abs(to.x) > 12.0 ? sign(to.x) : 0.0, to.y < -abs(to.x) * 0.4 ? -1.0 : 0.0);
	vec2 turned = vec2(way.x * sign(dFdx(UV.x) + 1e-9), way.y);
	bool rim = texture(TEXTURE, UV + vec2(turned.x, 0.0) * TEXTURE_PIXEL_SIZE).a < 0.5 || (way.y != 0.0 && texture(TEXTURE, UV - vec2(0.0, 1.0) * TEXTURE_PIXEL_SIZE).a < 0.5);
	vec3 shade = ring >= 0 ? vec3(1.0) : (ring >= -1 ? in_shade : far_off);
	if (ring < -3) {
		shade = vec3(max(0.0, 0.66 + 0.09 * float(ring + 3))) * vec3(0.8, 0.85, 1.0);
	}
	COLOR = vec4(rim && ring >= 1 ? edge : c.rgb * shade, c.a);
}
