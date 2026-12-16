extends SceneTree

# Talus (jefe del Nivel 2): los ataques de los jugadores le dan al cuerpo y al
# núcleo, su máquina de estados persigue y ataca, el rastro de lava y el magma queman, y el escorpión y la araña patrullan
# alrededor de donde los coloca el gestor de oleadas.

const TALUS := "res://personajes/enemigos_nivel2/jefe_nivel2/jefe_nivel2.tscn"
const CHARCO := "res://personajes/enemigos_nivel2/jefe_nivel2/ZonaLava.tscn"
const MAGMA := "res://personajes/enemigos_nivel2/jefe_nivel2/proyectil_magma.tscn"
const BOLA := "res://personajes/clases_jugador/mago/bola_fuego.tscn"
const FLECHA := "res://personajes/clases_jugador/tirador/flecha_raton.tscn"
const MAGO := "res://personajes/clases_jugador/mago/mago.tscn"
const GUERRERO := "res://personajes/clases_jugador/Guerrero/guerrero.tscn"
const TANQUE := "res://personajes/clases_jugador/tanque/tanque.tscn"
const NIVEL_2 := "res://niveles/nivel 2/nivel_oleada_2.tscn"

var raiz: Node2D


func _initialize() -> void:
	call_deferred("_comprobar")


func _crear(ruta: String, posicion: Vector2) -> Node2D:
	var nodo: Node2D = load(ruta).instantiate()
	nodo.position = posicion
	raiz.add_child(nodo)
	return nodo


## Vida que pierde Talus con un disparo de 20 lanzado a esa altura, desde ese lado.
func _disparar(talus: Node2D, ruta: String, altura: float, lado: float) -> int:
	var antes: int = talus.vida
	var proyectil := _crear(ruta, talus.position + Vector2(70.0 * lado, altura))
	proyectil.configurar(Vector2(-lado, 0), true, 20)
	await create_timer(0.5).timeout
	return antes - talus.vida


## Talus despierto en esa fase, con un mago con los pies a "separacion" de los suyos.
func _combate(lava: bool, separacion: Vector2) -> Array:
	var talus := _crear(TALUS, Vector2(400, 120))
	talus.fase_actual = talus.Fase.LAVA if lava else talus.Fase.PIEDRA
	var mago := _crear(MAGO, talus.position + separacion)
	mago.position -= mago.get_node("Colision Sombra").position
	mago.vida_maxima = 1000
	mago.vida = 1000
	return [talus, mago]


func _esperar_accion(talus: Node2D, accion: int, ataque := "") -> void:
	var limite := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limite and (talus.accion != accion or talus.ataque_actual_talus != ataque):
		await physics_frame
	assert(talus.accion == accion and talus.ataque_actual_talus == ataque, "Talus no llegó a %s %s." % [talus.Accion.keys()[accion], ataque])


func _terminar_combate(nodos: Array) -> void:
	for nodo in nodos:
		nodo.queue_free()
	await process_frame


func _comprobar_combate() -> void:
	# Persigue aunque el jugador esté fuera de su distancia de detección, y golpea una vez por ataque.
	var c := _combate(false, Vector2(-170, 30))
	var talus: Node2D = c[0]
	var mago: Node2D = c[1]
	await _esperar_accion(talus, talus.Accion.ATACANDO, "ataque_piedra")
	assert(absf(talus._pies_de(mago).y - talus._pies().y) <= talus.alto_golpe, "Ataca desde la fila del jugador.")
	await _esperar_accion(talus, talus.Accion.PERSIGUIENDO)
	assert(mago.vida == 1000 - talus.dano_piedra)
	assert(talus.tiempo_golpe_talus > 1.0, "Espera antes del siguiente golpe.")
	await _terminar_combate(c)

	# Con el jugador justo encima, se coloca a un lado antes de golpear.
	c = _combate(false, Vector2(0, -30))
	await _esperar_accion(c[0], c[0].Accion.ATACANDO, "ataque_piedra")
	assert(absf(c[0]._pies_de(c[1]).y - c[0]._pies().y) <= c[0].alto_golpe)
	await _terminar_combate(c)

	# Los puños alcanzan a los dos jugadores en el mismo ataque.
	c = _combate(false, Vector2(-35, 0))
	talus = c[0]
	var mago_derecho := _crear(MAGO, talus.position + Vector2(35, 0))
	mago_derecho.position -= mago_derecho.get_node("Colision Sombra").position
	mago_derecho.vida = 1000
	await _esperar_accion(talus, talus.Accion.ATACANDO, "ataque_piedra")
	await _esperar_accion(talus, talus.Accion.PERSIGUIENDO)
	assert(c[1].vida == 1000 - talus.dano_piedra, "El puño izquierdo hace daño.")
	assert(mago_derecho.vida == 1000 - talus.dano_piedra, "El puño derecho hace daño.")
	assert(c[1].position.x < talus.position.x - 35, "La onda izquierda empuja hacia afuera.")
	assert(mago_derecho.position.x > talus.position.x + 35, "La onda derecha empuja hacia afuera.")
	await _terminar_combate(c + [mago_derecho])

	# Aturdirlo corta el ataque sin daño; luego es inmune un rato.
	c = _combate(false, Vector2(-35, 0))
	talus = c[0]
	await _esperar_accion(talus, talus.Accion.ATACANDO, "ataque_piedra")
	await create_timer(0.3).timeout
	talus.aturdir(1.2)
	assert(talus.accion == talus.Accion.ATURDIDO and talus.ataque_actual_talus == "")
	await create_timer(1.0).timeout
	assert(talus.accion == talus.Accion.ATURDIDO and c[1].vida == 1000, "Aturdido no ataca.")
	await create_timer(0.4).timeout
	assert(talus.accion != talus.Accion.ATURDIDO)
	talus.aturdir(1.2)
	assert(talus.accion != talus.Accion.ATURDIDO, "No se le puede aturdir sin parar.")
	await _terminar_combate(c)

	# La erupción apunta al jugador, incluso lejos, y deja un respiro antes del golpe.
	c = _combate(true, Vector2(-150, 0))
	talus = c[0]
	talus.velocidad = 0.0
	await _esperar_accion(talus, talus.Accion.ATACANDO, "lanzar_lava")
	await _esperar_accion(talus, talus.Accion.PERSIGUIENDO)
	assert(talus.tiempo_golpe_talus > 0.0 and talus.tiempo_erupcion_talus > 4.0)
	var rocas := raiz.get_children().filter(func(n): return "posicion_destino" in n)
	assert(rocas.size() == talus.cantidad_magma)
	assert(rocas.any(func(r): return r.posicion_destino.distance_to(talus._pies_de(c[1])) < 1.0))
	await _terminar_combate(c + rocas)

	# Si cae su objetivo, deja de perseguir.
	c = _combate(false, Vector2(-150, 0))
	await _esperar_accion(c[0], c[0].Accion.PERSIGUIENDO)
	c[1].recibir_dano(1000)
	await _esperar_accion(c[0], c[0].Accion.PATRULLANDO)
	await _terminar_combate([c[0]])


func _comprobar() -> void:
	raiz = Node2D.new()
	root.add_child(raiz)
	current_scene = raiz

	# --- Cuerpo y núcleo ---
	var talus := _crear(TALUS, Vector2(400, 120))
	for animacion in ["despertar", "transformacion_lava", "aparicion_lava", "muerte"]:
		assert(not talus.imagen_personaje.sprite_frames.get_animation_loop(animacion), animacion + " no debe repetirse: el código espera su final.")
	talus.set_physics_process(false)
	talus.fase_actual = talus.Fase.PIEDRA
	talus.vida_maxima = 100000
	talus.vida = 100000
	for proyectil in [BOLA, FLECHA]:
		for lado in [-1.0, 1.0]:
			assert(await _disparar(talus, proyectil, -30.0, lado) == 20, "El núcleo recibe el daño completo.")
			assert(await _disparar(talus, proyectil, -10.0, lado) == 2, "El cuerpo reduce el 90 %.")

	# --- Cuerpo a cuerpo: un solo golpe aunque toque el cuerpo y el núcleo ---
	for ruta in [GUERRERO, TANQUE]:
		var heroe := _crear(ruta, talus.position + Vector2(-40, -25))
		heroe.voltear_hacia(1.0)
		heroe.dano = 20
		await create_timer(0.3).timeout
		var antes: int = talus.vida
		heroe.ejecutar_ataque_normal(null)
		await create_timer(0.6).timeout
		assert(antes - talus.vida == 20, "%s quitó %d." % [heroe.name, antes - talus.vida])
		heroe.queue_free()
	talus.queue_free()

	# --- Rastro de lava y magma ---
	var mago := _crear(MAGO, Vector2(300, 100))
	var pies: Vector2 = mago.get_node("Colision Sombra").global_position
	var charco := _crear(CHARCO, pies)
	assert(charco.get_node("Sprite2D").texture != null)
	var vida: int = mago.vida
	await create_timer(1.5).timeout
	assert(mago.vida < vida, "El charco quema a quien lo pisa.")
	charco.queue_free()
	await process_frame
	vida = mago.vida
	var magma := _crear(MAGMA, Vector2.ZERO)
	magma.lanzar(pies + Vector2(0, -100), pies)
	await create_timer(2.3).timeout
	assert(mago.vida == vida - magma.dano_magma, "El magma daña a quien está sobre la marca.")
	mago.queue_free()

	await _comprobar_combate()

	# --- Patrulla alrededor del punto de aparición ---
	var nivel: Node = load(NIVEL_2).instantiate()
	root.add_child(nivel)
	var gestor = nivel.get_node("GestorOleadas")
	for ruta in ["res://personajes/enemigos_nivel2/escorpion/escorpion.tscn", "res://personajes/enemigos_nivel2/arana_roca/arana_roca.tscn"]:
		gestor.spawnear_enemigo(load(ruta), Vector2(250, 120), func(): pass)
		var enemigo: Node2D = gestor.get_child(-1)
		var centro: Vector2 = enemigo.punto_origen if "punto_origen" in enemigo else enemigo.inicio
		assert(centro.distance_to(Vector2(250, 120)) < 40.0, "%s patrulla alrededor de %s." % [enemigo.name, centro])
		enemigo.queue_free()
	nivel.queue_free()
	await process_frame

	print("PASS: Talus recibe golpes en cuerpo y núcleo, persigue, ataca y se aturde bien, su lava y su magma queman, y las patrullas parten de donde aparecen.")
	quit()
