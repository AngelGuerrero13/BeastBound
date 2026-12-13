shader_type canvas_item;
render_mode unshaded;

uniform float segundos_por_fotograma : hint_range(0.05, 0.50, 0.01) = 0.14;

// El atlas contiene 40 fotogramas, ordenados de izquierda a derecha.
const ivec2 CUADRICULA = ivec2(8, 5);

void fragment() {
	ivec2 tam_fotograma = textureSize(TEXTURE, 0) / CUADRICULA;
	int total_fotogramas = CUADRICULA.x * CUADRICULA.y;
	int fotograma = int(floor(TIME / segundos_por_fotograma)) % total_fotogramas;
	ivec2 celda = ivec2(fotograma % CUADRICULA.x, fotograma / CUADRICULA.x);
	ivec2 pixel = clamp(ivec2(UV * vec2(tam_fotograma)), ivec2(0), tam_fotograma - ivec2(1));
	COLOR = texelFetch(TEXTURE, celda * tam_fotograma + pixel, 0);
}
