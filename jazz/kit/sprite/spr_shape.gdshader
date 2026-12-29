shader_type spatial;
render_mode unshaded;
// For the bake only: writes which way the surface looks (red, green) and how far away it is (blue).
uniform float near_m = 1.0;
uniform float span_m = 8.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	ALBEDO = vec3(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, clamp((-VERTEX.z - near_m) / span_m, 0.0, 1.0));
}
