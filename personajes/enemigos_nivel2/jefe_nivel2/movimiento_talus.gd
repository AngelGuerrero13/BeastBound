extends AnimatedSprite2D

## Desplazamientos pequeños alrededor del apoyo. Nunca se mueve la colisión al respirar.
var base: Vector2
var escala: Vector2
var tiempo := 0.0

func _ready() -> void:
	base = position
	escala = scale
	animation_changed.connect(_cambiar)


func _cambiar() -> void:
	tiempo = 0.0
	position = base
	scale = escala
	rotation = 0.0
	self_modulate = Color.WHITE
	queue_redraw()


func _process(delta: float) -> void:
	tiempo += delta
	var f := frame + frame_progress
	var lado := 1.0 if flip_h else -1.0
	var apoyo := 31.0
	var alto := 1.0
	var avance := 0.0
	var giro := 0.0
	var brillo := 0.0
	match animation:
		&"caminar", &"caminar_lava":
			var ciclo := (f - (3.0 if animation == &"caminar" else 1.0)) * TAU / 12.0
			# El pie se planta dos veces por ciclo. El torso llega un instante después.
			alto = 1.0 - 0.027 * cos(2.0 * ciclo)
			giro = 0.035 + 0.027 * sin(ciclo - 0.35)
			avance = 0.95 * sin(ciclo) + 0.45 * sin(2.0 * ciclo)
		&"ataque_piedra", &"ataque_lava":
			var lava := animation == &"ataque_lava"
			var contacto := 6.0 if lava else 7.0
			var carga := smoothstep(0, 3.8, f)
			var golpe := smoothstep(contacto - 2.0, contacto + 0.15, f)
			var regreso := smoothstep(8.6, 11.8, f)
			var rebote := sin(PI * clampf((f - contacto) / 1.9, 0, 1))
			avance = (-2.8 * carga + 8.8 * golpe) * (1 - regreso)
			giro = (-0.055 * carga + 0.11 * golpe) * (1 - regreso)
			alto = 1 + 0.035 * (carga - golpe) - 0.07 * rebote
			brillo = 0.26 * (carga - golpe) + 0.38 * rebote
			apoyo = 33.6 if lava else 30.2
		&"lanzar_lava":
			alto = 1 - 0.07 * sin(PI * minf(f / 3, 1)) + 0.055 * sin(PI * clampf((f - 3) / 6, 0, 1))
			brillo = smoothstep(1, 6, f) * (1 - smoothstep(6, 9, f)) * 0.48
			apoyo = 29.6
		&"reposo_lava":
			apoyo = 33.6
		&"sumergido_lava", &"aparicion_lava", &"despertar", &"enterrado":
			apoyo = 31.6
			if animation == &"despertar" or animation == &"aparicion_lava":
				avance = sin(tiempo * 40) * (1 - smoothstep(5, 9, f)) * 0.85
				alto = 1.0 + 0.06 * sin(f * PI / 2) * (1 - smoothstep(8, 12, f))
				brillo = 0.45 * smoothstep(3, 8, f) * (1 - smoothstep(8, 11, f))
		&"transformacion_lava":
			avance = -5 * sin(PI * minf(f / 4, 1))
			giro = avance * 0.02
			apoyo = 31.0 + 4 * smoothstep(1, 3, f) * (1 - smoothstep(7, 9, f))
			brillo = 0.55 * sin(PI * minf(f / 9, 1))
		_:
			apoyo = 30.0
	scale = escala * Vector2(1.0 - 0.52 * (alto - 1.0), alto)
	rotation = lado * giro
	position = base + Vector2(lado * avance + sin(rotation) * apoyo, 31.0 - apoyo * alto)
	self_modulate = Color(1.0 + brillo, 1.0 + brillo * 0.55, 1.0 + brillo * 0.22)
	if animation in [&"despertar", &"aparicion_lava", &"transformacion_lava", &"caminar", &"caminar_lava"]:
		queue_redraw()


func _draw() -> void:
	var f := frame + frame_progress
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / scale)
	if animation == &"caminar" or animation == &"caminar_lava":
		var tramo := f - (3.0 if animation == &"caminar" else 1.0)
		var t := fposmod(tramo, 6.0) / 5.0
		if t < 1:
			var x := 10.0 if fposmod(tramo, 12.0) < 6.0 else -10.0
			if flip_h:
				x = -x
			for i in 5:
				var polvo := Vector2(x + (i - 2) * (1.8 + 3 * t), 30 - (3 + i % 3) * t)
				draw_circle(polvo, 1 + 2 * t, Color(0.85, 0.57, 0.45, 0.5 * (1 - t)))
		return
	if animation not in [&"despertar", &"aparicion_lava", &"transformacion_lava"]:
		return
	var fuga := animation == &"transformacion_lava"
	for i in 18:
		var u := clampf((f - (i % 6) * 0.82) / 6.5, 0, 1)
		if u <= 0 or u >= 1:
			continue
		var lado := 1.0 if i % 2 == 0 else -1.0
		var arco := 4 * u * (1 - u)
		var p := Vector2(lado * lerpf(28 + i % 5, 10 + i % 9, u), 28 - (11 + i % 4 * 9) * u)
		p += Vector2(lado * 10, -15 - i % 4 * 3) * arco
		if fuga:
			p = Vector2(lado * (11 + 30 * u), 30 - (16 + i % 7 * 4) * arco)
		if animation != &"despertar" or i % 3 == 0:
			draw_rect(Rect2(p, Vector2(1.4, 3) * arco), Color("ffac2e"))
			draw_rect(Rect2(p, Vector2.ONE * arco), Color("fff4a4"))
		else:
			# Fragmentos con borde oscuro y una cara iluminada por el núcleo.
			var r := (2.5 + i % 3) * sin(PI * u)
			if r < 0.5:
				continue
			var roca := PackedVector2Array()
			for k in 6:
				roca.append(p + Vector2.from_angle(i + u * lado * PI + k * TAU / 6) * r)
			draw_colored_polygon(roca, Color("814247"))
			draw_colored_polygon(PackedVector2Array([roca[0], roca[1], roca[2], p]), Color("d58c70"))
			roca.append(roca[0])
			draw_polyline(roca, Color("321924"), 0.8)
