<div align="center">

# BeastBound

**Un proyecto desarrollado por Sixglitch**

*Beat 'em up cooperativo en 2.5D para 1 a 4 jugadores. Un grupo de guerreros animales cruza territorio enemigo, oleada tras oleada, para rescatar a su rey y liberar a su pueblo.*

</div>

---

## Contenido

- [Historia](#historia)
- [Estado del proyecto](#estado-del-proyecto)
- [Cómo ejecutar el juego](#cómo-ejecutar-el-juego)
- [Jugabilidad](#jugabilidad)
- [Personajes](#personajes)
- [Controles](#controles)
- [Niveles y enemigos](#niveles-y-enemigos)
- [Partidas guardadas](#partidas-guardadas)
- [Mecánicas planificadas](#mecánicas-planificadas)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Pruebas automáticas](#pruebas-automáticas)
- [Créditos](#créditos)

## Historia

En un mundo de magia y seres fantásticos, dos reinos comparten una misma isla, separados por un gran abismo y unidos por una ruta comercial marítima:

| Reino | Habitantes | Gobernante | Carácter |
| :--- | :--- | :--- | :--- |
| **Bestalia** | Animales antropomórficos | Rey Kaelen | Agrícola y ganadero. Construcciones de roca y madera entre tierras fértiles, junto a la pradera y el bosque encantado. Comercia alimentos. |
| **Prodigia** | Monstruos | Rey Gólgotar, destituido por su hijo Dórogar | Militar e industrial. Se alza sobre roca volcánica, rica en acero y carbón. Comercia herramientas y armas. |

Ambos pueblos vivieron en paz hasta que Dórogar, primogénito de Gólgotar, dio un golpe de Estado contra su padre. El nuevo rey quiere apoderarse de los recursos de Bestalia y esclavizar a sus habitantes para conquistar después las islas vecinas.

Con engaños, Dórogar invita a Kaelen a Prodigia, lo toma como rehén y ataca Bestalia. Los mejores guerreros del reino no pueden defenderla: estaban lejos, en una expedición para contactar con otros reinos. Al volver encuentran su hogar destruido, a su rey cautivo y a parte de su pueblo raptado. Así comienza su viaje hacia Prodigia para rescatarlos y poner fin a la tiranía de Dórogar.

## Estado del proyecto

El juego está **en desarrollo**. Estado actual de cada parte:

| Parte | Estado |
| :--- | :--- |
| Menú, ajustes, tres partidas guardadas, selección de personajes y mapa | Jugable |
| Cooperativo local de 1 a 4 jugadores | Jugable |
| Cuatro clases con ataque normal, cargado y definitivo | Jugable |
| Tutorial | Jugable |
| Nivel 1: cinco oleadas y jefe | Jugable |
| Nivel 2 | En desarrollo: escenario y una oleada; su jefe existe como escena, pero aún no está conectado al nivel |
| Nivel 3 | Próximamente: aparece bloqueado en el mapa |

## Cómo ejecutar el juego

Necesitas [Godot](https://godotengine.org/) 4.7.

1. Clona el repositorio:

   ```bash
   git clone https://github.com/AngelGuerrero13/BeastBound.git
   ```

2. En Godot, elige **Importar** y selecciona el archivo `project.godot`.
3. Espera a que termine la importación de recursos y pulsa **F5**.

Para probar solo la escena abierta, por ejemplo un nivel, usa **F6**.

## Jugabilidad

El recorrido de una partida es: menú principal, elección de partida, selección de personajes, mapa y nivel.

- **Combate con profundidad:** los personajes se mueven en ocho direcciones y saltan. Importa tanto el ataque como la posición en el escenario.
- **Oleadas:** al comenzar un combate la cámara se bloquea. Cuando cae el último enemigo, la cámara se libera y un cartel indica que se puede avanzar.
- **Energía:** cada ataque normal que acierta llena dos reservas, una para el ataque cargado y otra para la definitiva. Tras usar la definitiva hay que esperar entre 10 y 15 segundos, según la clase, antes de volver a llenarla.
- **Avance en equipo:** para salir del Nivel 1 y de la arena del jefe, todos los jugadores vivos deben llegar a la salida. La vida y la energía se conservan en el siguiente.
- **Jugadores caídos:** si alguien cae, el resto continúa. Al pasar de nivel, vuelve con la mitad de su vida máxima.
- **Derrota:** ocurre cuando caen todos los jugadores. Se puede reiniciar el nivel o volver al menú principal.

## Personajes

Cada jugador elige un personaje distinto; no se pueden repetir dentro del equipo.

| Personaje | Clase | Ataque cargado | Definitiva |
| :--- | :--- | :--- | :--- |
| **Mapache** | Tanque | Embestida que aturde | Escudo temporal que evita el daño y detiene proyectiles |
| **Croakus**, el sapo | Mago | Bola mágica potenciada | Cura a los aliados cercanos |
| **Nutria** | Guerrero | Golpe de daño aumentado | Daño en área a su alrededor |
| **Ratón** | Tirador | Abanico de flechas | Flecha especial que empuja y envenena |

## Controles

El jugador 1 puede usar teclado y ratón o mando; el jugador 2, teclado o mando; los jugadores 3 y 4, mando.

| Acción | Jugador 1 | Jugador 2 | Mando (disposición Xbox) |
| :--- | :--- | :--- | :--- |
| **Moverse** | W A S D | Flechas o I J K L | Stick izquierdo |
| **Saltar** | Espacio | N | A |
| **Ataque normal** | Clic izquierdo | T | X o RB |
| **Ataque cargado** | Mantener clic derecho | Mantener Y | Mantener B o LB |
| **Definitiva** | Ctrl | Solo con mando | Y |
| **Unirse / confirmar** | Enter | Espacio | A |
| **Volver** (selección de personajes) | Retroceso | Tab | B |
| **Pausa** | Escape | Escape | Start |

El ataque cargado del Tanque se mantiene para cargar y se suelta para embestir.

En **Ajustes** se pueden reasignar las teclas del jugador 1 (excepto la definitiva), cambiar los volúmenes y elegir el modo de pantalla.

## Niveles y enemigos

| Nivel | Escenario | Enemigos | Jefe |
| :--- | :--- | :--- | :--- |
| **Tutorial** | Granero | Espantapájaros de práctica | Ninguno |
| **Nivel 1** | Bosque | Hongos cuerpo a cuerpo, tirador, explosivo y tanque | Arbusto gigante, con ataques de espinas, esporas y raíces |
| **Nivel 2** | Terreno volcánico de roca y lava | Volador, araña, escorpión | Talus, un gólem con fase de piedra y fase de lava |

El Escorpión y la Araña Roca también están creados para el Nivel 2, pero todavía no aparecen en sus oleadas.

## Partidas guardadas

Hay tres espacios independientes, cada uno con el nombre del equipo, el nivel y el avance. Se guarda desde el menú de pausa con **Guardar partida**; volver al menú principal no guarda automáticamente.

Se conservan el nivel y la posición y vida de cada jugador. Los enemigos y las oleadas se reinician al cargar.

## Estructura del repositorio

| Ruta | Contenido |
| :--- | :--- |
| [`assets/`](assets) | Arte, música y efectos de sonido |
| [`niveles/`](niveles) | Tutorial, niveles, plantillas, puntos de aparición y progreso entre niveles |
| [`personajes/`](personajes) | Personaje base, clases jugables, enemigos y jefes |
| [`ui/`](ui) | Menús, mapa, selección de personajes, HUD, ajustes y partidas |
| [`tests/`](tests) | Pruebas automáticas |

Documentación para el equipo:

- [Dónde editar en Godot](EDITAR_GODOT.md): nodos y escenas de niveles, personajes y menús.
- [Menús](ui/README.md): pantallas, ajustes y guardado.
- [Tutorial](niveles/tutorial/README.md): escena y decoración del granero.
- [Preferencias de trabajo](AGENTS.md): convenciones para escenas, nodos y scripts.

## Pruebas automáticas

Los scripts de [`tests/`](tests) comprueban, entre otras cosas, los niveles, las partidas, la energía, el HUD y la selección de personajes. Se ejecutan con una carpeta de datos aislada para no tocar las partidas reales. Las instrucciones para Windows y Linux están en [tests/README.md](tests/README.md).

## Créditos

**Equipo Sixglitch:** Javiera Maluenda, Jorge Muñoz, Priscilla Álvarez, Constanza Araya, Ángel Guerrero y Renato Martínez.

Parte de la interfaz usa el paquete gratuito [Sprout Lands UI](https://cupnooble.itch.io/sprout-lands-asset-pack) de Cup Nooble, cuya licencia solo permite proyectos no comerciales. Sus condiciones están en [read_me.txt](assets/art/ui/Sprout%20Lands%20-%20UI%20Pack%20-%20Basic%20pack/read_me.txt).
