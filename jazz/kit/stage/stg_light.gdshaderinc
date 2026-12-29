// The rules of StgLight (stg_light.gd) for the picture. Change both together: tests/test_stg_screen.gd compares them.
uniform vec2 light;                // for this layer
uniform vec2 light_air;            // where it hangs, and what to add to a place of the world to compare the two (StgLight.air)
uniform vec2 air;
uniform float light_angle = 0.0;
uniform float power = 1.0;
uniform vec4 rings = vec4(86.0, 118.0, 205.0, 9999.0);
uniform vec2 cell = vec2(10.0, 6.0);
uniform vec2 ray_reach = vec2(70.0, 300.0);
uniform vec2 rays[6];
uniform int n_rays = 0;

float cell_distance(vec2 p, vec2 from) {
	float row = floor(p.y / cell.y);
	float off = mod(row, 2.0) * floor(cell.x * 0.5);
	return distance(vec2(floor((p.x + off) / cell.x) * cell.x - off + cell.x * 0.5, (row + 0.5) * cell.y), from);
}

int ring_of(float d) {
	vec4 r = step(rings * max(power, 0.01), vec4(d));
	return 2 - int(r.x + r.y + r.z + r.w);
}

bool in_ray(vec2 world) {
	float far = cell_distance(world + air, light_air);
	if (n_rays == 0 || far < ray_reach.x || far > ray_reach.y * power) {
		return false;
	}
	vec2 d = world + air - light_air;
	float a = atan(d.x, d.y) - light_angle;
	for (int i = 0; i < n_rays; i++) {
		if (abs(a - rays[i].x) < rays[i].y) {
			return true;
		}
	}
	return false;
}

int dark(float d) {
	return power < 1.0 ? int(ceil((1.0 - power) * (1.0 - power) * (10.0 + d / 120.0))) : 0;
}
