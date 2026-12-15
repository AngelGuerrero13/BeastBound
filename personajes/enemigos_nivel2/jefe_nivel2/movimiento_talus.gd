extends AnimatedSprite2D

## Desplazamientos pequeños alrededor del apoyo. Nunca se mueve la colisión al respirar.
## Escala de las hojas antiguas (celdas de más de 300 px). Las nuevas, de 96 px,
## usan la escala del propio nodo.
@export var escala_hojas_grandes := 0.2

var base: Vector2
var escala_nodo: Vector2
var escala: Vector2
var tiempo := 0.0

func _ready() -> void:
	base = position
	escala_nodo = scale
	_elegir_escala()
	animation_changed.connect(_cambiar)


func _elegir_escala() -> void:
	var cuadro := sprite_frames.get_frame_texture(animation, 0)
	escala = Vector2.ONE * escala_hojas_grandes if cuadro.get_height() > 200 else escala_nodo


func _cambiar() -> void:
	tiempo = 0.0
	_elegir_escala()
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
		&"reposo_piedra":
			# Un solo dibujo mientras no haya hoja de reposo: respira un poco.
			alto = 1.0 + 0.012 * sin(tiempo * 2.6)
			apoyo = 36.0
		&"caminar":
			apoyo = 36.0
		&"ataque_piedra":
			# Los dibujos ya llevan el movimiento; aquí solo se enciende la lava.
			apoyo = 36.0
			brillo = 0.3 * smoothstep(0, 2.8, f) * (1.0 - smoothstep(3, 6, f))
		&"enterrado", &"despertar":
			# El montón está dibujado más arriba que los pies del gólem ya formado.
			apoyo = [30.75, 34.5, 36.0][clampi(frame - 14, 0, 2)] if animation == &"despertar" else 30.0
			if animation == &"despertar":
				avance = sin(tiempo * 40) * smoothstep(2, 6, f) * (1 - smoothstep(12, 15, f)) * 0.85
		&"caminar_lava":
			var ciclo := (f - 1.0) * TAU / 12.0
			# El pie se planta dos veces por ciclo. El torso llega un instante después.
			alto = 1.0 - 0.027 * cos(2.0 * ciclo)
			giro = 0.035 + 0.027 * sin(ciclo - 0.35)
			avance = 0.95 * sin(ciclo) + 0.45 * sin(2.0 * ciclo)
		&"ataque_lava":
			var contacto := 6.0
			var carga := smoothstep(0, 3.8, f)
			var golpe := smoothstep(contacto - 2.0, contacto + 0.15, f)
			var regreso := smoothstep(8.6, 11.8, f)
			var rebote := sin(PI * clampf((f - contacto) / 1.9, 0, 1))
			avance = (-2.8 * carga + 8.8 * golpe) * (1 - regreso)
			giro = (-0.055 * carga + 0.11 * golpe) * (1 - regreso)
			alto = 1 + 0.035 * (carga - golpe) - 0.07 * rebote
			brillo = 0.26 * (carga - golpe) + 0.38 * rebote
			apoyo = 33.6
		&"lanzar_lava":
			alto = 1 - 0.07 * sin(PI * minf(f / 3, 1)) + 0.055 * sin(PI * clampf((f - 3) / 6, 0, 1))
			brillo = smoothstep(1, 6, f) * (1 - smoothstep(6, 9, f)) * 0.48
			apoyo = 29.6
		&"reposo_lava":
			apoyo = 33.6
		&"sumergido_lava", &"aparicion_lava":
			apoyo = 31.6
			if animation == &"aparicion_lava":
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
	if animation in [&"aparicion_lava", &"transformacion_lava", &"caminar", &"caminar_lava"]:
		queue_redraw()


func _draw() -> void:
	var f := frame + frame_progress
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / scale)
	if animation == &"caminar" or animation == &"caminar_lava":
		# En la hoja de piedra apoya un pie en el cuadro 0 y el otro en el 5.
		var tramo := f * 12.0 / 9.0 + 6.0 if animation == &"caminar" else f - 1.0
		var t := fposmod(tramo, 6.0) / 5.0
		var suelo := 35.0 if animation == &"caminar" else 30.0
		if t < 1:
			var x := 10.0 if fposmod(tramo, 12.0) < 6.0 else -10.0
			if flip_h:
				x = -x
			for i in 5:
				var polvo := Vector2(x + (i - 2) * (1.8 + 3 * t), suelo - (3 + i % 3) * t)
				draw_circle(polvo, 1 + 2 * t, Color(0.85, 0.57, 0.45, 0.5 * (1 - t)))
		return
	if animation not in [&"aparicion_lava", &"transformacion_lava"]:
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
		draw_rect(Rect2(p, Vector2(1.4, 3) * arco), Color("ffac2e"))
		draw_rect(Rect2(p, Vector2.ONE * arco), Color("fff4a4"))
