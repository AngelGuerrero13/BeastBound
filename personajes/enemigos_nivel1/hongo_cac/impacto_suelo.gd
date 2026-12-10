@tool
extends Node2D

# El AnimationPlayer controla la expansión y la disipación del impacto.
@export_range(0.0, 1.0) var avance := 0.0:
	set(valor):
		avance = valor
		queue_redraw()

const TIERRA := Color("#674044")
const ARCILLA := Color("#bd805d")
const LUZ := Color("#ffe2a1")

func _draw() -> void:
	if avance <= 0.0 or avance >= 1.0:
		return
	var expansion := ease(minf(avance * 2.5, 1.0), 0.4)
	var opacidad := 1.0 - smoothstep(0.52, 1.0, avance)
	for i in 9:
		var angulo := TAU * i / 9.0 + 0.22
		var rumbo := Vector2.from_angle(angulo)
		var largo := (15.0 + float(i * 7 % 13)) * expansion
		var mitad := rumbo * largo * 0.57
		var quiebre := mitad + rumbo.orthogonal() * (2 if i % 2 == 0 else -3)
		var plano := Vector2(1.0, 0.45)
		var punta := (rumbo * largo * plano).round()
		var fisura := PackedVector2Array([Vector2.ZERO, (mitad * plano).round(), (quiebre * plano).round(), punta])
		draw_polyline(fisura, Color(TIERRA, opacidad), 1.4)
		draw_line((mitad * plano).round(), ((mitad - rumbo.orthogonal() * 4) * plano).round(), Color(ARCILLA, opacidad), 1.0)

	# Arcos separados y piedras con distintas alturas mantienen la silueta legible.
	var onda := 1.0 - pow(1.0 - avance, 3)
	for i in 12:
		var arco := PackedVector2Array()
		for j in 4:
			var a := TAU * (i + j * 0.19) / 12.0
			arco.append((Vector2.from_angle(a) * Vector2(33, 13) * onda).round())
		draw_polyline(arco, Color(LUZ, (1.0 - avance) * 0.85), 1.0)
	for i in 11:
		var rumbo := Vector2.from_angle(TAU * i / 11.0 + 0.37)
		var vuelo := minf(avance * (1.05 + float(i % 4) * 0.08), 1.0)
		var pos := rumbo * Vector2(21 + i % 5 * 3, 9) * vuelo
		pos.y -= (11 + i % 4 * 4) * 4.0 * vuelo * (1.0 - vuelo)
		pos = pos.round()
		var lado := 2.0 if i % 3 == 0 else 1.0
		draw_rect(Rect2(pos, Vector2(lado + 1, lado + 1)), Color(TIERRA, opacidad))
		draw_rect(Rect2(pos, Vector2(lado, lado)), Color(ARCILLA.lerp(LUZ, 0.5), opacidad))
	# Nubes bajas escalonadas, con el borde superior iluminado por el golpe.
	for i in 6:
		var fase := clampf((avance - 0.06 - (i % 3) * 0.035) * 1.32, 0.0, 1.0)
		if fase <= 0.0 or fase >= 1.0:
			continue
		var lado := -1 if i % 2 == 0 else 1
		var centro := Vector2(lado * (4 + (15 + i % 3 * 4) * fase), (i % 3 - 1) * 3 - 5 * fase).round()
		var ancho := roundf(2 + 4 * fase)
		var alfa := sin(fase * PI) * 0.82
		draw_rect(Rect2(centro, Vector2(ancho * 2, 3)), Color(ARCILLA, alfa))
		draw_rect(Rect2(centro + Vector2(2,-2), Vector2(ancho, 2)), Color(LUZ, alfa * 0.72))
