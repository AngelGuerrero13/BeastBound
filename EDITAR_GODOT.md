# Dónde editar en Godot

Los nombres del árbol indican qué cambia cada nodo. Las capas decorativas están numeradas; su profundidad real se ajusta en **Ordering → Z Index**.

## Nivel 1

Abre `niveles/nivel 1/nivel 1.tscn`.

| Ruta en el árbol | Qué editar |
| --- | --- |
| Fondo → Suelo Pasto | Baldosas del camino y suelo. |
| Fondo → Color Fondo | Color base detrás de la vegetación. |
| Fondo → Capa 1 Siluetas | Siluetas lejanas. |
| Fondo → Capa 2 Rocas | Rocas de fondo. |
| Fondo → Capa 3 Vegetacion Lejana | Árboles y arbustos del fondo. |
| Fondo → Capa 4 Arboles Grandes | Árboles cercanos. |
| Fondo → Capa 5 Arbustos Grandes | Arbustos cercanos. |
| Fondo → Capa 6 Brotes | Brotes pequeños. |
| Fondo → Capa 7 Pared Superior | Dibujo del muro superior y sus arbustos. |
| Fondo → Capa 8 Flores | Arbustos con flores. |
| Fondo → Capa 9 Piedras | Piedras decorativas. |
| Fondo → Capa 10 Maleza Frontal | Maleza que aparece delante del muro. |
| Limites Nivel → Pared Superior → Colision Superior | Límite físico de arriba. |
| Limites Nivel → Pared Inferior → Colision Inferior | Límite físico de abajo. |
| Limites Nivel → Paredes Laterales | Colision Izquierda y Colision Derecha. |
| Puntos Oleadas | Marcadores de las cinco oleadas. |
| Camara Nivel | Zoom y encuadre del nivel. Anticipación y suavizado están en la raíz Nivel 1. |
| Ambiente → Polen Suave | Partículas doradas detrás de los personajes. Amount controla la cantidad en todo el nivel; Initial Velocity, la velocidad; Color, la opacidad. |

Las capas 1 a 10 usan los TileSet `assets/art/fondos/vegetacion_editable/01_Siluetas.tres` a `10_MalezaInferior.tres`; los nombres de esos archivos se conservan. **Color Fondo** usa `color_fondo.png` de esa carpeta. No se han añadido fondos. Para pintar piezas completas, usa **TileMap → Patrones**. Más detalles en `assets/art/fondos/vegetacion_editable/COMO_EDITAR.md`.

Cada nivel es una escena independiente: `niveles/tutorial/tutorial.tscn`, `niveles/nivel 1/nivel_oleda_1.tscn`, `niveles/nivel 1/JefeZona/jefe_nivel_1.tscn` y `niveles/nivel 2/nivel_oleada_2.tscn`. Los niveles de oleadas heredan de `niveles/plantilla_niveles/nivel_oleada_base/nivel_oleda.tscn` y la arena del jefe de `nivel_jefe_base.tscn`; ambas heredan de `nivel_base.tscn`, que trae **Interfaz Global** (el HUD), la cámara y los límites.

## Paso entre niveles

El autoload **Progreso** (`niveles/progreso.gd`) carga cada nivel en segundo plano con la pantalla de carga y conserva vida, vida máxima, daño, energía e inventario de cada jugador:

- Tutorial → **Boton Avanzar** abre el **Siguiente Nivel** del nodo raíz (Nivel 1).
- Nivel 1 → al terminar las oleadas, **GestorOleadas → ZonaSalida** abre **Escena Jefe**.
- Arena del jefe → al derrotar a **GestorJefe → Jefe Arbusto** se activa **ZonaSalida**; cuando todos los jugadores vivos la cruzan, se abre **GestorJefe → Siguiente Nivel** (`arena_talus_piedra.tscn`).
- El mapa selector abre directamente la escena elegida en **Escenas Niveles**.

## Nivel 2

Son tres escenas seguidas: Talus de piedra, oleadas y Talus de lava. El jefe está en `personajes/enemigos_nivel2/jefe_nivel2/jefe_nivel2.tscn`; su nodo **Nucleo** es el punto débil y **HitBox** el cuerpo, que reduce casi todo el daño. Sus ataques se ajustan en el Inspector de **Jefe Talus**, grupo **Ataques Talus**: alcance y altura del golpe, esperas entre ataques y pausa entre aturdimientos. Su rastro es `ZonaLava.tscn`, con el último fotograma de `Transformación del gólem de magma.png`.

- **Arena Talus Piedra** está en `niveles/nivel 2/arena_talus_piedra.tscn`. Es la entrada desde el mapa y reutiliza los primeros 512 px del terreno de Nivel 2. Bajo **Fondo** están **Suelo Roca** y **Pared Superior**. El suelo, las rocas con lava, las rocas de fondo y las montañas usan los TileSet que ya están en `assets/art/fondos/nivel_2/`.
- **PuntosSpawn** agrupa la aparición de los héroes. **Limites Nivel** contiene las paredes físicas. **GestorJefe → Jefe Talus** es la fase de piedra: despierta al acercarse un jugador o al recibir un golpe. Al quedarse con el 40 % de la vida (**Umbral Transformacion**) se hunde en la lava y se activa **GestorJefe → ZonaSalida**; cuando la pisan todos los jugadores vivos, un fundido breve abre el **Siguiente Tramo** asignado en la raíz de la arena.
- **Oleadas del Nivel 2** está en `niveles/nivel 2/nivel_oleada_2.tscn`. Los enemigos de cada oleada (escorpiones, arañas y phantoms) se asignan en **GestorOleadas → Oleada N Enemigos**. Como en el Nivel 1, en **GestorOleadas → Emboscadas** hay cuatro por contacto (**Emboscada 1** a **4**, entre oleadas) y otras que acorralan por detrás (**Emboscada Oleada 2** a **5**); cada una tiene su lista **Enemigos** y su **PuntoSpawn**. Después de la última oleada, **GestorOleadas → ZonaSalida** abre con un fundido el **Siguiente Tramo** de la raíz.
- **Arena Talus Lava** está en `niveles/nivel 2/arena_talus_lava.tscn`. Reutiliza los últimos 512 px del suelo, las rocas y la muralla del Nivel 2. **Fondo → Poza Lava** contiene el recorte de `rocas_y_lava.png`. **GestorJefe → Jefe Talus** tiene activado **Empieza En Lava**: sale de la poza al acercarse un jugador, con la vida con la que terminó la fase de piedra. Al derrotarlo se completa el Nivel 2 y **ZonaSalida** vuelve al mapa. **PuntosSpawn** determina dónde llegan los héroes.

Guardar recuerda la escena del nivel, la posición y la vida de cada jugador (por p1…p4). Al volver a entrar a ese nivel desde el mapa, los jugadores aparecen donde se guardó. Las partidas guardadas con la antigua escena Mundo conservan su nivel, pero no las posiciones.

**Polen Suave** guarda en la escena una textura `GradientTexture2D` de 2 × 2 píxeles y un gradiente de aparición y desaparición. Son 360 partículas repartidas a lo largo del nivel, de 1 a 2,5 px/s, escala de 0,65 a 1,05 y opacidad máxima del 62%; se dibujan detrás de los personajes y de su interfaz. No añade fondos ni rayos de luz.

## Personajes

Abre `personajes/personajeBase/personaje_base.tscn` para cambios compartidos por todos los personajes. Abre `personajes/mago/mago.tscn`, `tanque/tanque.tscn`, `enemigoBasico/enemigo_basico.tscn` o `muñecoPrueba/muñeco_prueba.tscn` para cambios propios de cada uno.

- **Imagen Personaje** y **Sombra**: dibujo y sombra.
- **Colision Cuerpo** y **Colision Sombra**: formas físicas.
- **Animaciones Personaje**: pistas de animación.
- **Camara Personaje**: cámara de la escena individual; el nivel usa Camara Nivel.
- **Barra Vida Enemigo**: barra sobre el enemigo. **Barra Ataque Cargado** está oculta: la carga se ve en el HUD.
- **Energía** (Inspector de cada clase, igual para los cuatro): cada ataque normal que acierta da **Carga Por Golpe**; el cargado gasta **Costo Cargado** y la definitiva **Costo Definitiva** (cada uno tiene su reserva). Tras usar la definitiva, no vuelve a cargar hasta que pasan los segundos de **Recarga Definitiva**. El cargado se usa manteniendo el botón **Tiempo Requerido** segundos (en el tanque se mantiene y se suelta, con **Tiempo Maximo Carga**).
- **Retrato** y **Anillo Definitiva** (Inspector de cada clase): imagen y color del anillo que usa el HUD.
- El HUD se edita en `ui/interfaz_jugador/interfaz_jugador.tscn`: **Interfaz → Retrato Personaje**, **Anillo Definitiva** (carga de la definitiva), **Anillo Recarga** (gris, oculto; solo sale durante la recarga) y **Marco Vida** (tabla) → **Corazones Vida** y **Barra Cargado**. Sus texturas son recortes de `assets/art/ui/HUD/icono HUD.png` guardados en `ui/interfaz_jugador/texturas/`; los corazones (10×10) están en `corazones.png`, en esa misma carpeta. Hay un corazón por cada 2 de **Vida Maxima** del personaje, 5 por fila; si hay más, la tabla crece hacia abajo. La posición en pantalla está en `interfaz_global.tscn → Interfaces`.
- En el mago, **Origen Disparo** marca dónde sale el proyectil. En `bola_fuego.tscn`, **Colision Proyectil** y **Animacion Fuego** controlan su forma y dibujo.

`PersonajeBase.tscn` de la raíz es una escena vacía anterior; la base compartida está en `personajes/personajeBase/personaje_base.tscn`.

### Balance de los personajes

Se edita en el nodo raíz de cada escena de `personajes/clases_jugador/` (Vida Maxima y Vida deben ir iguales). Los enemigos están pensados para golpes de 1 a 3: un hongo común tiene 6 de vida.

| Clase | Vida | Daño | Golpes por segundo | Velocidad |
| --- | --- | --- | --- | --- |
| Guerrero | 12 | 3 | 1,5 | 110 |
| Mago | 8 | 2 | 1,5 | 100 |
| Tirador | 8 | 1 | 2 | 125 |
| Tanque | 16 | 1 | 2 | 90 |

## Menús

La pantalla completa se abre en `ui/seleccion_partidas.tscn`. **Fondo** usa `assets/art/ui/partidas_editables/fondo_pradera/pradera_base.png`. **Animacion del Fondo** contiene las hojas y el nodo **Animacion Viento**; selecciona ese nodo y reproduce **Viento** desde el panel Animación para previsualizarlo. La animación no se reproduce automáticamente mientras espera aprobación. Los carteles se editan por separado en `ui/seleccion_partidas/cartel_1.tscn`, `cartel_2.tscn` y `cartel_3.tscn`. Cada nodo **Tabla** muestra una imagen editable en `assets/art/ui/partidas_editables/maderas_musgo/`. Las plantillas antiguas se conservan en `assets/art/ui/partidas_editables/plantillas.tres`, pero ya no se cargan en los carteles.

Abre `ui/menu_principal.tscn`:

- **Fondo → Imagen Granja**: textura `ui/introduccion_granja.svg`.
- **Centro Menu → Margen Interior → Botones Menu**: Boton Jugar, Accesos Menu y Boton Guardar Partida.
- **Boton Jugar → Icono Jugar**: textura guardada en `ui/icono_jugar.tres`, extraída de la lámina original para verse también en el editor.
- **Accesos Menu**: grupos de ajustes, créditos y salida. Cada uno tiene su botón y Etiqueta Boton. **Jugar** está sobre ellos.
- **Libro Ajustes**: abre `ui/ajustes_menu.tscn` para editar las páginas **Audio**, **Pantalla** y **Controles**, sus ilustraciones, marcadores y botón de volver. Los tres botones están bajo **Marcadores**. El nodo **Libro** mantiene el mismo fondo y las ilustraciones están en `assets/art/ui/libro_ajustes/`. Para ver otra página en el editor, muestra su nodo **Dibujo** y su nodo **Pagina** y oculta los demás.
- **Ventanas Menu → Centro Ventana → Panel Ventana → Margen Interior → Contenido Ventana**: Créditos y los ajustes de pausa. Estos últimos se editan en `ui/ajustes_pausa.tscn`.

Para previsualizar una ventana, activa **Visible** en Ventanas Menu y en el panel deseado; desactiva el otro panel. Al ejecutar, el script muestra el panel elegido. Los ajustes se sincronizan con los datos guardados.

En `ui/seleccion_partidas.tscn`, **Carteles → Cartel 1 / Cartel 2 / Cartel 3** identifica las tres escenas independientes. Abre la escena de cada cartel para editar sus controles; **Boton Volver** está en la raíz de la pantalla principal.

Usa **F6** para probar la escena abierta o **F5** para iniciar desde el menú principal. Los scripts mantienen las transiciones, el comportamiento, los ajustes y las partidas. Se conserva la ruta guardada `Nivel 1/Mago` para que las partidas anteriores sigan cargando.

La selección usa carteles de 480 píxeles de ancho. En cada **Cartel**, **Boton Eliminar** es la X rojiza: visible en los dos ejemplos guardados y oculta en el espacio vacío. La confirmación también es editable en la raíz: **Confirmar Borrado → Panel Borrado**, con **Titulo Borrado**, **Detalle Borrado**, **Boton Cancelar** y **Boton Eliminar**. Activa Visible de Confirmar Borrado para previsualizarla y vuelve a ocultarla antes de guardar. **Madera Borrado** usa la tabla limpia `partidas_editables/tabla_1.png`. El estilo Eliminar está en **ui/tema_partidas.tres**.

La barra de progreso mide dos tercios del ancho anterior. **Detalle Partida** se oculta en los espacios vacíos. El cartel de guardar se edita en **menu_principal.tscn → Centro Menu → Margen Interior → Botones Menu → Boton Guardar Partida**; sus estilos usan **cartel_sin_cuerdas.png** y su texto es GUARDAR PARTIDA. Ese PNG y sus prompts están en **assets/art/ui/partidas_rusticas**.


## Ratón tirador integrado

La selección de Ratón (índice 3) de `niveles/spawn/puntos_spawn.tscn` instancia `personajes/clases_jugador/raton_tirador/raton_tirador.tscn`. Ya no instancia el muñeco de prueba. El mismo spawner se usa en Tutorial y Nivel 1.

El script activo es `personajes/clases_jugador/Tirador/tirador.gd`, que hereda de `personajes/personajeBase/personaje_base.gd` y llama a su física. La base conserva los controles por prefijo de jugador, movimiento, salto, vida y bloqueo al atacar. El script antiguo `raton_tirador.gd` no está conectado a la escena.

- **Imagen Personaje → Animacion Raton**: usa `assets/art/personajes/tirador/raton.png`, la misma imagen de la selección. Sprite Frames conserva las entradas para reposo, caminar, caminar_arriba, caminar_abajo y atacar con textura visible. La imagen disponible es una pose; el movimiento visual actual es un balanceo, no una secuencia nueva de pasos dibujados.
- **Animaciones Personaje**: animaciones editables de reposo, caminar y atacar; solo desplazan la imagen hija y no cambian el movimiento físico heredado.
- **Imagen Personaje → Origen Flecha**: origen del disparo que acompaña al salto.
- En `flecha_raton.tscn`, **Imagen Flecha → Asta Flecha / Punta Flecha** son polígonos editables que hacen visible el proyectil.

La prueba `tests/raton_integracion_check.gd` comprueba herencia, texturas visibles, aparición desde la selección 3, movimiento en cuatro direcciones, controles P2 independientes de P1, salto, daño, disparo y cambio de Tutorial a Nivel 1. Ejecútala con APPDATA en una carpeta aislada `test-appdata`.
