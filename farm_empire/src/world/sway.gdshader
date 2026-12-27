shader_type canvas_item;
// Mece las plantas desplazando filas enteras de píxeles: conserva la rejilla del pixel art.
varying float height;
varying float phase;

void vertex() {
	height = -VERTEX.y;
	phase = MODEL_MATRIX[3].x * 0.05 + MODEL_MATRIX[3].y * 0.03;
}

void fragment() {
	float push = sin(TIME * 1.6 + phase) * clamp((height - 4.0) / 26.0, 0.0, 1.0) * 1.2;
	COLOR = texture(TEXTURE, UV + vec2(floor(push + 0.5) * TEXTURE_PIXEL_SIZE.x, 0.0)) * COLOR;
}
