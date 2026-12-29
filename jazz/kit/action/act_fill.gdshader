shader_type canvas_item;
// Shows a picture of pixels at any size (ActPixelView.fills): inside a small pixel its own colour, on the seam between two a mix that is
// one pixel of the window wide. At 2, 3, 4 times the size nothing is mixed at all. The texture needs the linear filter.

void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	vec2 seam = floor(at + 0.5);
	COLOR = texture(TEXTURE, (seam + clamp((at - seam) / fwidth(at), -0.5, 0.5)) * TEXTURE_PIXEL_SIZE);
}
