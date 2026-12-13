shader_type canvas_item;
render_mode unshaded;

// Distancia a la costa, lecho de lava y distancia a su eje en RGB.
uniform sampler2D flujo_mapa : filter_linear, repeat_disable;
uniform float oleaje : hint_range(0.0, 2.0) = 1.0;
uniform float viento : hint_range(0.0, 2.0) = 1.0;
uniform float fuego : hint_range(0.0, 2.0) = 1.0;

// Coordenadas del dibujo original, independientes del tamaño del selector.
const vec2 MAPA = vec2(1920.0, 1080.0);
const vec3 MAR = vec3(0.0, 117.0, 133.0) / 255.0;
const vec2 ANTORCHAS[20] = vec2[20](
	vec2(1085,487), vec2(1122,355), vec2(1187,411), vec2(1285,413),
	vec2(1318,397), vec2(1369,363), vec2(1402,351), vec2(1398,419),
	vec2(1482,419), vec2(1548,453), vec2(1568,467), vec2(1549,487),
	vec2(1579,551), vec2(1486,541), vec2(1237,559), vec2(1276,607),
	vec2(1346,615), vec2(1724,373), vec2(1739,349), vec2(1757,569)
);

bool es_mar(vec3 c) {
	return distance(c, MAR) < 0.035;
}

bool es_humo(vec3 c) {
	return min(distance(c, vec3(0.83, 0.71, 0.67)),
		distance(c, vec3(0.61, 0.50, 0.47))) < 0.12;
}

// Cada bocanada nace casi inmóvil y gana amplitud al subir.
float penacho(vec2 p, vec2 boca, vec2 extremo, float ancho) {
	float altura = clamp((p.y - boca.y) / (extremo.y - boca.y), 0.0, 1.0);
	float eje = mix(boca.x, extremo.x, altura);
	float radio = mix(6.0, ancho, altura);
	return smoothstep(0.0, 0.36, altura)
		* (1.0 - smoothstep(radio, radio + 12.0, abs(p.x - eje)))
		* smoothstep(extremo.y - 16.0, extremo.y, p.y);
}

// Los reflejos se forman en grupos, se alargan y vuelven a fundirse con el mar.
float reflejo(vec2 p, float t) {
	vec2 banda = vec2(p.x + 21.0 * sin(p.y * 0.014), p.y + 3.0 * sin(p.x * 0.023));
	float lomo = sin(banda.y * 0.24 - t * 1.65 + 0.55 * sin(banda.x * 0.033 + t * 0.3));
	float grupo = sin(banda.x * 0.039 + banda.y * 0.052 - t * 0.68)
		+ 0.66 * sin(banda.x * 0.018 - banda.y * 0.09 + t * 0.44);
	return smoothstep(0.69, 0.98, lomo) * smoothstep(0.65, 1.4, grupo);
}

// El río serpentea hacia el salto; los brillos recorren sus curvas.
float eje_rio(float y) {
	float superior = mix(813.0, 846.0, smoothstep(222.0, 251.0, y));
	float curva = mix(superior, 793.0, smoothstep(251.0, 301.0, y));
	return mix(curva, 884.0, smoothstep(301.0, 367.0, y));
}

float anillo(vec2 p, vec2 origen, float t) {
	float ciclo = fract(t * 0.56);
	float radio = length((p - origen) * vec2(0.58, 1.0));
	float borde = abs(radio + 1.4 * sin(p.x * 0.083 + ciclo * 3.0) - mix(4.0, 34.0, ciclo));
	float arco = 0.45 + 0.55 * smoothstep(-0.62, 0.74, sin(p.x * 0.13 + ciclo * 3.8));
	return (1.0 - smoothstep(0.6, 2.5, borde)) * sin(ciclo * 3.14159) * arco;
}

void fragment() {
	vec2 p = UV * MAPA;
	float t = TIME;
	vec4 base = texture(TEXTURE, UV);
	vec3 c = base.rgb;
	bool mar = es_mar(c);
	bool cortina = p.x > 862.0 && p.x < 907.0 && p.y > 398.0 && p.y < 474.0;
	float brisa = sin(t * 0.81) + 0.42 * sin(t * 1.37 + 1.2);
	vec2 q = floor(p * 0.5) * 2.0 + 1.0;
	vec3 flujo = texture(flujo_mapa, UV).rgb;
	if (mar && !cortina) {
		float distancia = flujo.r * 72.0;
		float fase = distancia * 0.31 + t * 1.8 + 0.7 * sin(q.x * 0.035 + q.y * 0.022);
		float orilla = smoothstep(0.36, 0.99, cos(fase)) * (1.0 - smoothstep(2.0, 20.0, distancia));
		// Una rompiente aparece por tramos a medida que el oleaje alcanza la costa.
		float rompiente = 0.52 + 0.48 * sin(q.x * 0.029 - q.y * 0.017 + t * 0.63);
		// El campo de distancia también contiene la sombra del penacho dibujado.
		float bajo_humo = smoothstep(1310.0, 1390.0, p.x) * (1.0 - smoothstep(108.0, 177.0, p.y));
		float luz = 0.16 * reflejo(q, t) + 0.27 * orilla * rompiente * (1.0 - bajo_humo);
		if (p.x > 845.0 && p.x < 965.0 && p.y > 475.0 && p.y < 540.0) {
			luz += 0.49 * anillo(q, vec2(889, 480), t)
				+ 0.27 * anillo(q, vec2(893, 481), t + 0.83);
		}
		c = mix(c, vec3(0.51, 0.85, 0.85), clamp(luz * oleaje, 0.0, 1.0));
	}

	// Las crestas grandes ya están pintadas en estas franjas de mar abierto.
	bool mar_abierto = (p.y < 73.0 && ((p.x > 32.0 && p.x < 146.0) || (p.x > 251.0 && p.x < 354.0)
			|| (p.x > 889.0 && p.x < 993.0) || p.x > 1784.0))
		|| (p.y > 1012.0 && ((p.x > 1370.0 && p.x < 1500.0) || p.x > 1795.0))
		|| (p.x < 89.0 && p.y > 860.0 && p.y < 899.0);
	if (mar_abierto) {
		float fase = t * 0.79 + p.x * 0.006;
		vec2 vaiven = round(oleaje * vec2(8.0 * sin(fase), 2.3 * cos(fase + p.x * 0.05)));
		vec3 ola = texture(TEXTURE, UV + vaiven / MAPA).rgb;
		// Transponer también los tonos intermedios del borde de cada cresta.
		if (base.b >= base.r && base.g >= base.r && ola.b >= ola.r && ola.g >= ola.r && (!es_mar(ola) || !mar)) {
			c = ola;
		}
	}

	bool cauce = p.x > 767.0 && p.x < 917.0 && p.y > 218.0 && p.y < 498.0;
	bool lago = length((p - vec2(497.0, 450.0)) / vec2(61.0, 28.0)) < 1.0;
	if (cauce || lago) {
		bool salto = cauce && p.x > 857.0 && p.x < 914.0 && p.y > 376.0;
		bool agua = base.b > base.r + 0.16 && base.g > base.r + 0.13;
		bool espuma = salto && base.r > 0.78 && base.g > 0.92 && base.b > 0.91;
		if ((agua && (!mar || cortina)) || espuma) {
			float brillo;
			if (salto) {
				// Las hebras se aceleran al caer. La espuma se reúne en la base.
				float altura = clamp((q.y - 382.0) / 93.0, 0.0, 1.0);
				float calle = sin(q.x * 0.53 + 0.72 * sin(q.x * 0.17 + altura * 4.0 + t * 0.53));
				float viaje = 14.0 * sqrt(altura + 0.12) - t * 5.8;
				float pulso = sin(viaje + 1.6 * sin(q.x * 0.24));
				brillo = smoothstep(0.03, 0.94, pulso) * smoothstep(-0.61, 0.83, calle) * 0.60;
				float pie = smoothstep(460.0, 483.0, q.y);
				float borboton = sin(q.x * 0.25 + t * 3.0 + sin(q.y * 0.42 - t * 2.6));
				brillo = mix(brillo, 0.25 + 0.45 * smoothstep(-0.3, 0.9, borboton), pie);
				c = mix(c, vec3(0.34, 0.78, 0.85), clamp(oleaje * (0.14 + pie * 0.19) * (1.0 - brillo), 0.0, 1.0));
			} else {
				float lateral = lago ? q.x - 497.0 : q.x - eje_rio(q.y);
				float tramo = sin(q.y * (lago ? 0.21 : 0.14) - t * (lago ? 0.95 : 2.65)
					+ 0.8 * sin(lateral * 0.068));
				float claros = sin(lateral * 0.16 + sin(q.y * 0.042 - t * 0.69));
				brillo = smoothstep(0.6, 0.99, tramo) * smoothstep(-0.15, 0.84, claros) * (lago ? 0.23 : 0.35);
			}
			c = mix(c, vec3(0.91, 1.0, 0.98), clamp(oleaje * brillo, 0.0, 1.0));
		}
	}

	if (p.x > 990.0) {
		float humo = penacho(p, vec2(1458, 201), vec2(1655, -10), 125.0);
		humo = max(humo, penacho(p, vec2(1118, 380), vec2(1055, 222), 28.0));
		humo = max(humo, penacho(p, vec2(1746, 771), vec2(1813, 680), 36.0));
		humo = max(humo, penacho(p, vec2(1411, 804), vec2(1427, 739), 9.0));
		if (humo > 0.0) {
			float bocanada = p.y * 0.023 + t * 1.04;
			float remolino = sin(p.x * 0.030 + p.y * 0.011 - t * 0.70);
			vec2 desplazamiento = vec2(5.1 * sin(bocanada) + 2.6 * remolino + 1.8 * brisa,
				3.8 * cos(bocanada + p.x * 0.016) + 1.4 * remolino) * humo * viento;
			vec3 muestra = texture(TEXTURE, UV + round(desplazamiento) / MAPA).rgb;
			if ((es_humo(base.rgb) || mar) && (es_humo(muestra) || es_mar(muestra))) {
				if (es_humo(muestra) || !mar) {
					c = muestra;
				}
				if (es_humo(muestra)) {
					c *= 1.0 + 0.026 * viento * humo * sin(bocanada + p.x * 0.018);
				}
			}
		}

		// La veta sigue el cauce entre los puentes. En las pozas el calor sube en remolinos.
		if (flujo.g > 0.48 && base.r > 0.87 && base.g > 0.22 && base.b < 0.24) {
			float lateral = flujo.b * 255.0 - 128.0;
			float curso = q.y * 0.085 - t * 1.48 + 1.4 * sin(lateral * 0.075 + q.y * 0.029);
			bool poza = p.y > 710.0 || p.x < 1240.0 || p.y < 228.0;
			if (poza) {
				curso = lateral * 0.070 + 1.8 * sin(q.y * 0.12 + t * 0.55)
					+ sin(q.x * 0.038 - t * 0.36) - t * 0.79;
			}
			float islas = sin(q.x * 0.055 + q.y * 0.036 - t * 0.56);
			float filamento = smoothstep(0.66, 0.99, sin(curso + 0.48 * islas))
				* (0.53 + 0.47 * smoothstep(-0.8, 0.62, islas));
			float calor = 0.55 + 0.45 * sin(q.y * 0.043 + lateral * 0.11 - t * 0.58);
			c = mix(c, vec3(1.0, 0.86, 0.29), clamp(fuego * filamento * calor * 0.51, 0.0, 1.0));
		}

		if (p.x > 1068.0 && p.x < 1775.0 && p.y > 325.0 && p.y < 624.0) {
			for (int i = 0; i < 20; i++) {
				vec2 d = p - ANTORCHAS[i];
				if (abs(d.x) < 16.0 && d.y < 7.0 && d.y > -23.0) {
					float fase = float(i) * 2.39;
					float pulso = 0.57 * sin(t * 4.8 + fase) + 0.30 * sin(t * 7.1 + fase * 1.42)
						+ 0.13 * sin(t * 10.2 + fase * 0.7);
					// Se estira la llama dibujada desde la mecha; el soporte queda quieto.
					float punta = smoothstep(0.0, 12.0, -d.y);
					float limite = 1.0 - smoothstep(5.0, 10.0, abs(d.x));
					vec2 aire = vec2(1.35 * brisa + 1.45 * sin(t * 3.2 + fase - punta), 3.1 * pulso);
					vec3 llama = texture(TEXTURE, UV + round(aire * punta * limite * fuego) / MAPA).rgb;
					bool calido = base.r > 0.8 && base.g > 0.24 && base.r > base.b + 0.32;
					bool luz = llama.r > 0.8 && llama.g > 0.24 && llama.r > llama.b + 0.32;
					if (calido || luz) {
						c = llama;
					}
					float halo = 1.0 - smoothstep(1.0, 15.0, length(d - vec2(0.0, -4.0)));
					c += vec3(0.075, 0.036, 0.008) * halo * halo * (0.65 + pulso * 0.35) * fuego;
					break;
				}
			}
		}
	}
	// Unas gotas cortas describen un arco y se pierden en la espuma al caer.
	if (p.x > 859.0 && p.x < 923.0 && p.y > 459.0 && p.y < 491.0) {
		float gotas = 0.0;
		for (int i = 0; i < 7; i++) {
			float semilla = float(i) * 0.618034;
			float edad = fract(t * (0.93 + 0.34 * fract(semilla)) + semilla);
			float lado = mod(float(i), 2.0) * 2.0 - 1.0;
			vec2 origen = vec2(889.0 + lado * (6.0 + 10.0 * fract(semilla)), 480.0);
			vec2 gota = origen + vec2(lado * (7.0 + 5.0 * fract(semilla * 2.7)) * edad,
				-(8.0 + 6.0 * fract(semilla * 3.0)) * 4.0 * edad * (1.0 - edad) + 4.0 * edad);
			float radio = length((q - gota) * vec2(1.0, 0.79));
			gotas = max(gotas, (1.0 - smoothstep(0.65, 1.95, radio)) * sin(edad * 3.14159));
		}
		c = mix(c, vec3(0.89, 0.99, 0.96), clamp(gotas * 0.82 * oleaje, 0.0, 1.0));
	}
	COLOR = vec4(c, base.a);
}
