extends Control
## Cartel "¡VAMOS!" que avisa que se puede avanzar: la bandera aparece y
## parpadea. Los nodos (Bandera, Texto Vamos) se editan en cartel_vamos.tscn;
## aquí solo va la animación.

var _tween_cartel: Tween


func _ready() -> void:
	visible = false


## Muestra el cartel durante "duracion" segundos (0 = hasta llamar ocultar()).
func mostrar(duracion: float = 5.0) -> void:
	_detener()
	visible = true
	modulate.a = 1.0
	if duracion <= 0.0:
		return
	_tween_cartel = create_tween()
	var parpadeos := maxi(int(duracion / 0.8), 1)
	for i in parpadeos:
		_tween_cartel.tween_property(self, "modulate:a", 0.45, 0.4)
		_tween_cartel.tween_property(self, "modulate:a", 1.0, 0.4)
	_tween_cartel.tween_callback(ocultar)


func ocultar() -> void:
	_detener()
	visible = false


func _detener() -> void:
	if _tween_cartel and _tween_cartel.is_valid():
		_tween_cartel.kill()
