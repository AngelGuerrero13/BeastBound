extends Area2D
## Emboscada: enemigos que aparecen por el lado de PuntoSpawn (normalmente por
## detrás del jugador). GestorOleadas los mete siempre dentro de la pantalla y
## del suelo, aunque PuntoSpawn quede fuera.
##   Oleada = 0: se activa cuando un jugador cruza AreaActivacion y funciona como
##               una oleada: bloquea la cámara donde está y, al despejarla, la
##               suelta y muestra "¡Vamos!". Sus enemigos no cuentan para las oleadas.
##   Oleada = N: acorrala: aparece "Retraso" segundos después de que empiece la
##               Oleada N y sus enemigos cuentan para despejarla (AreaActivacion
##               no se usa).

signal activada(escenas: Array[PackedScene], posicion: Vector2)

@export var enemigos: Array[PackedScene] = []
@export var punto_spawn: Marker2D
@export_range(0, 5) var oleada: int = 0
@export_range(0.0, 10.0, 0.5) var retraso: float = 2.0

var usada: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func enemigos_validos() -> Array:
	return enemigos.filter(func(e): return e != null)

func _on_body_entered(body: Node2D) -> void:
	if usada or oleada > 0 or not body.is_in_group("Jugador"):
		return
	if punto_spawn == null:
		push_warning("Emboscada '%s': falta asignar Punto Spawn en el inspector." % name)
		return
	usada = true
	activada.emit.call_deferred(enemigos, punto_spawn.global_position)
