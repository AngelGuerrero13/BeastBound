extends Node

## Conserva el estado de los jugadores entre escenas de nivel independientes
## (nivel de oleadas -> arena del jefe -> Nivel 2) y hace la carga asíncrona
## del siguiente nivel con la pantalla de carga (ui/carga.tscn).

const CARGA := "res://ui/carga.tscn"

## Estadísticas que se copian de un nivel al siguiente, si el personaje las tiene.
const PROPIEDADES := ["vida_maxima", "vida", "dano", "velocidad", "energia_actual", "energia_definitiva", "espera_definitiva", "inventario"]

## Fracción de la vida máxima con la que vuelve un jugador que cayó en el nivel anterior.
const VIDA_AL_REVIVIR := 0.5

## prefijo ("p1".."p4") -> { propiedad: valor }
var jugadores: Dictionary = {}
var nivel_actual: int = 1
var niveles_completados: Array[int] = []
var cambiando := false


## Empieza una partida nueva: olvida las estadísticas de la anterior.
func reiniciar() -> void:
	jugadores.clear()
	niveles_completados.clear()
	nivel_actual = 1
	cambiando = false


func completar_nivel(numero: int) -> void:
	if numero not in niveles_completados:
		niveles_completados.append(numero)
	nivel_actual = maxi(nivel_actual, numero + 1)


## Copia las estadísticas de los jugadores de la escena actual.
## Solo si esa escena es un nivel (tiene PuntosSpawn): al salir del mapa o de un menú
## no hay jugadores y no deben darse por caídos.
func guardar_jugadores() -> void:
	var escena := get_tree().current_scene
	if escena == null or not escena.has_node("PuntosSpawn"):
		return
	var vivos := {}
	for jugador in get_tree().get_nodes_in_group("Jugador"):
		if jugador.is_queued_for_deletion() or not escena.is_ancestor_of(jugador):
			continue
		if jugador.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if not ("es_jugador" in jugador and jugador.es_jugador) or not "prefijo_input" in jugador:
			continue
		var datos := {}
		for propiedad in PROPIEDADES:
			if propiedad in jugador:
				var valor = jugador.get(propiedad)
				datos[propiedad] = valor.duplicate(true) if valor is Dictionary or valor is Array else valor
		jugadores[jugador.prefijo_input] = datos
		vivos[jugador.prefijo_input] = true
	# Quien murió en el nivel anterior no está en la escena: vuelve con parte de su vida.
	for prefijo in Ajustes.jugadores_seleccionados:
		if not vivos.has(prefijo):
			var datos: Dictionary = jugadores.get(prefijo, {})
			datos["vida"] = 0
			jugadores[prefijo] = datos


## Aplica las estadísticas guardadas a un personaje recién creado (antes de añadirlo al árbol).
func aplicar_a(jugador: Node) -> void:
	if not "prefijo_input" in jugador or not jugadores.has(jugador.prefijo_input):
		return
	var datos: Dictionary = jugadores[jugador.prefijo_input]
	for propiedad in datos:
		if propiedad in jugador:
			var valor = datos[propiedad]
			jugador.set(propiedad, valor.duplicate(true) if valor is Dictionary or valor is Array else valor)
	if "vida" in jugador and "vida_maxima" in jugador:
		if jugador.vida <= 0:
			jugador.vida = maxi(1, ceili(jugador.vida_maxima * VIDA_AL_REVIVIR))
		jugador.vida = mini(jugador.vida, jugador.vida_maxima)


## Guarda a los jugadores y carga `ruta` en segundo plano mostrando la pantalla de carga.
## Con guardar = false los jugadores vuelven con lo que traían al entrar (reinicio).
func cambiar_nivel(ruta: String, guardar := true) -> Error:
	if cambiando:
		return ERR_BUSY
	if ruta.begins_with("uid://"):
		var id := ResourceUID.text_to_id(ruta)
		if not ResourceUID.has_id(id):
			return ERR_FILE_NOT_FOUND
		ruta = ResourceUID.get_id_path(id)
	if not ResourceLoader.exists(ruta):
		push_error("Progreso: no existe la escena '%s'." % ruta)
		return ERR_FILE_NOT_FOUND
	if guardar:
		guardar_jugadores()
	cambiando = true
	var arbol := get_tree()
	var anterior := arbol.current_scene
	var carga: Node = load(CARGA).instantiate()
	carga.escena_destino = ruta
	carga.tree_exited.connect(func(): cambiando = false, CONNECT_ONE_SHOT)
	arbol.root.add_child(carga)
	arbol.current_scene = carga
	if is_instance_valid(anterior):
		anterior.queue_free()
	Ajustes.reanudar()
	return OK


## Cambia a un tramo ya cargado conservando el estado de los héroes.
func cambiar_tramo(escena: PackedScene) -> Error:
	if cambiando:
		return ERR_BUSY
	guardar_jugadores()
	var arbol := get_tree()
	var resultado := arbol.change_scene_to_packed(escena)
	if resultado == OK:
		cambiando = true
		arbol.scene_changed.connect(_terminar_cambio_tramo, CONNECT_ONE_SHOT)
	return resultado


func _terminar_cambio_tramo() -> void:
	cambiando = false
	Ajustes.reanudar()


## La escena actual es un nivel jugable (tiene PuntosSpawn) que se puede volver a empezar.
func puede_reiniciar_nivel() -> bool:
	var escena := get_tree().current_scene
	return escena != null and escena.has_node("PuntosSpawn") and not escena.scene_file_path.is_empty()


## Vuelve a empezar el nivel actual desde el principio. Los jugadores entran con
## las estadísticas que traían al llegar a él, no con las del momento de morir.
func reiniciar_nivel() -> Error:
	if not puede_reiniciar_nivel():
		return ERR_UNAVAILABLE
	return cambiar_nivel(get_tree().current_scene.scene_file_path, false)
