shader_type canvas_item;
// Globos de aviso: suben y bajan un píxel para llamar la atención.
void vertex() {
	VERTEX.y += floor(sin(TIME * 3.0 + MODEL_MATRIX[3].x * 0.02) * 1.5 + 0.5);
}
