shader_type canvas_item;
// Changes one palette into another while drawing. Every colour of the picture must be one of from_colors.
uniform int count = 16;
uniform vec4 from_colors[32];
uniform vec4 to_colors[32];
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;      // modulate; COLOR in fragment() already holds the texture, using it would darken everything twice

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	for (int i = 0; i < count; i++) {
		vec3 d = abs(c.rgb - from_colors[i].rgb);
		if (max(d.r, max(d.g, d.b)) < 0.003) {
			c.rgb = to_colors[i].rgb;
			break;
		}
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c * tint;
}
