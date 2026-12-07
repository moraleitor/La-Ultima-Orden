class_name AvisosHud
extends CanvasLayer
## Indicadores de espera (cortar, cocinar, lavar) pegados a la mira.
## Van en pantalla y no en la mesa, así que siguen la vista del jugador a donde mire.
## Los carteles viejos sobre la tabla y la hornilla se apagan para no duplicar.

const ANCHO := 150.0
const ALTO_BARRA := 9.0
const SEPARACION := 38.0
const DESPLAZAMIENTO_Y := 64.0
const TINTA := Color(0.93, 0.9, 0.78)
const FONDO := Color(0.03, 0.03, 0.035, 0.78)

var _lienzo: Control
var _tabla: Tabla
var _hornilla: Hornilla
var _fregadero: Fregadero
var _platos := -1
var _fuente: Font
var _drag: DragController
var _guia_t := -1.0              # segundos desde que empezó la guía de controles; -1 = ya pasó
var _turno_t := -1.0
const GUIA_TRAS_INTRO := 0.8      # la guía se va (con fundido) justo cuando llega el primer cliente


func _ready() -> void:
	layer = 4
	add_to_group("avisos_hud")
	_fuente = ThemeDB.fallback_font
	_lienzo = Control.new()
	_lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_dibujar)
	add_child(_lienzo)
	# Espera un cuadro para que la mesa ya esté lista.
	await get_tree().process_frame
	_tabla = get_tree().get_first_node_in_group("tabla") as Tabla
	_hornilla = get_tree().get_first_node_in_group("hornilla") as Hornilla
	_fregadero = get_tree().get_first_node_in_group("fregadero") as Fregadero
	for nombre in ["IndicadorCorte", "IndicadorHornilla"]:
		for n in get_tree().root.find_children(nombre, "Label3D", true, false):
			n.set_process(false)
			(n as Label3D).visible = false
	Events.platos_limpios_cambio.connect(func(n: int) -> void: _platos = n)
	_drag = get_tree().root.find_child("DragController", true, false) as DragController
	# La guía de controles se muestra solo durante la introducción, antes del primer cliente.
	_guia_t = 0.0
	Events.turno_iniciado.connect(func() -> void: _turno_t = 0.0)


func _process(delta: float) -> void:
	if _guia_t >= 0.0:
		_guia_t += delta
	if _turno_t >= 0.0:
		_turno_t += delta
		if _turno_t > GUIA_TRAS_INTRO:
			_guia_t = -1.0
			_turno_t = -1.0
	_lienzo.queue_redraw()


func _dibujar() -> void:
	var avisos: Array = _avisos_activos()
	var centro := _lienzo.size * 0.5
	var y := centro.y + DESPLAZAMIENTO_Y
	for a in avisos:
		_dibujar_aviso(Vector2(centro.x - ANCHO * 0.5, y), a)
		y += SEPARACION

	_dibujar_mira(centro)
	if get_tree().paused:
		pass
	elif _guia_t >= 0.0:
		_dibujar_guia()
	else:
		_lienzo.draw_string(
			_fuente, Vector2(_lienzo.size.x - 250.0, _lienzo.size.y - 22.0),
			"Esc: pausa    Espacio: ver pedido", HORIZONTAL_ALIGNMENT_RIGHT, 226.0, 11, Color(TINTA, 0.4)
		)

	# Platos limpios del nivel 2, siempre en una esquina baja.
	if _platos >= 0 and _fregadero != null:
		var texto := "PLATOS LIMPIOS  %d" % _platos
		var col := TINTA if _platos > 0 else Color(0.85, 0.25, 0.2)
		_lienzo.draw_string(
			_fuente, Vector2(24.0, _lienzo.size.y - 22.0), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col
		)


func _avisos_activos() -> Array:
	var lista: Array = []
	if _tabla != null and not _tabla.bloqueada:
		var ing := _tabla.ingrediente
		if is_instance_valid(ing) and ing.estado == Ingrediente.Estado.CRUDO and _tabla.progreso > 0.0:
			lista.append({
				"texto": "CORTANDO", "valor": _tabla.progreso / Config.CORTE_SEGUNDOS,
				"color": Color(0.72, 0.76, 0.8), "extra": "%.1f s" % maxf(Config.CORTE_SEGUNDOS - _tabla.progreso, 0.0),
			})
	if _hornilla != null and not _hornilla.bloqueada:
		var ing2 := _hornilla.ingrediente
		if is_instance_valid(ing2):
			match ing2.estado:
				Ingrediente.Estado.CORTADO:
					lista.append({
						"texto": "COCINANDO", "valor": _hornilla.tiempo / Config.COCCION_SEGUNDOS,
						"color": Color(1.0, 0.8, 0.4),
						"extra": "%.1f s" % maxf(Config.COCCION_SEGUNDOS - _hornilla.tiempo, 0.0),
					})
				Ingrediente.Estado.COCIDO:
					var margen := maxf(Niveles.quemado_segundos() - _hornilla.tiempo, 0.0)
					var total := maxf(Niveles.quemado_segundos() - Config.COCCION_SEGUNDOS, 0.01)
					lista.append({
						"texto": "A PUNTO", "valor": margen / total,
						"color": Color(0.6, 0.8, 0.3), "extra": "%.1f s" % margen,
					})
				Ingrediente.Estado.QUEMADO:
					lista.append({
						"texto": "QUEMADO", "valor": 1.0,
						"color": Color(0.9, 0.3, 0.25), "extra": "",
					})
	if _fregadero != null and _fregadero.tiene_plato() and _fregadero.progreso > 0.0:
		lista.append({
			"texto": "LAVANDO", "valor": _fregadero.progreso,
			"color": Color(0.5, 0.78, 0.85),
			"extra": "%.1f s" % (Fregadero.SEGUNDOS_LAVADO * (1.0 - _fregadero.progreso)),
		})
	return lista


func _dibujar_aviso(origen: Vector2, a: Dictionary) -> void:
	var valor := clampf(a["valor"], 0.0, 1.0)
	var caja := Rect2(origen + Vector2(-8, -6), Vector2(ANCHO + 16, SEPARACION - 6))
	_lienzo.draw_rect(caja, FONDO)
	_lienzo.draw_rect(caja, Color(a["color"], 0.45), false, 1.0)
	_lienzo.draw_string(_fuente, origen + Vector2(0, 11), a["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, a["color"])
	if a["extra"] != "":
		_lienzo.draw_string(_fuente, origen + Vector2(0, 11), a["extra"], HORIZONTAL_ALIGNMENT_RIGHT, ANCHO, 13, TINTA)
	var barra := Rect2(origen + Vector2(0, 17), Vector2(ANCHO, ALTO_BARRA))
	_lienzo.draw_rect(barra, Color(0.12, 0.12, 0.13, 1.0))
	_lienzo.draw_rect(Rect2(barra.position, Vector2(ANCHO * valor, ALTO_BARRA)), a["color"])
	_lienzo.draw_rect(barra, Color(0, 0, 0, 0.8), false, 1.0)


# Mira del centro: un punto que se agranda cuando apuntas a algo con lo que se puede interactuar.
func _dibujar_mira(centro: Vector2) -> void:
	var interactivo := false
	var mensaje := ""
	if _drag != null and is_instance_valid(_drag):
		var f: Fregadero = _drag.fregadero
		var objetivo = _drag.estacion_apuntada()
		interactivo = objetivo != null
		if _drag.arrastrando_sucio != null:
			interactivo = _drag.apunta_al_fregadero()
			mensaje = "SUELTA EL PLATO AQUÍ" if interactivo else "LLEVA EL PLATO AL FREGADERO"
		elif f != null and f.tiene_plato() and _drag.apunta_al_fregadero():
			interactivo = true
			if not f.lavando and f.progreso < 1.0:
				mensaje = "MANTÉN EL CLIC PARA LAVAR"
		elif objetivo is PlatoSucio:
			mensaje = "CLIC: AGARRAR EL PLATO SUCIO"
	var col := Color(1.0, 0.85, 0.5, 0.95) if interactivo else Color(TINTA, 0.45)
	_lienzo.draw_circle(centro, 2.2, col)
	if interactivo:
		_lienzo.draw_arc(centro, 9.0 + sin(Time.get_ticks_msec() * 0.008) * 1.2, 0.0, TAU, 24, col, 1.6, true)
	if mensaje != "":
		var ancho := _fuente.get_string_size(mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pos := Vector2(centro.x - ancho * 0.5, centro.y - 26.0)
		_lienzo.draw_string(_fuente, pos + Vector2(1, 1), mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.9))
		_lienzo.draw_string(_fuente, pos, mensaje, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


# Tarjeta con los controles, para que nadie se quede sin saber qué botón usar al empezar.
# Va pegada a la izquierda y angosta para no tapar la mira ni la mesa.
func _dibujar_guia() -> void:
	var lineas: Array = [
		["MOUSE", "mirar alrededor"],
		["A / D", "moverte a los lados"],
		["CLIC IZQ. (mantén)", "agarrar y arrastrar"],
		["EN LA TABLA", "mantén el clic: cortar"],
		["EN LA HORNILLA", "suelta lo cortado: cocina"],
		["EN EL PLATO", "suelta lo cocinado"],
		["AL CLIENTE", "suelta el plato sobre él"],
		["CLIC DERECHO", "tirar lo que apuntas"],
		["CLIC EN UN PAPEL", "elegir el pedido"],
		["ESPACIO (mantén)", "pedido ampliado"],
		["ESC", "pausa y salir"],
	]
	if Niveles.nivel == 2:
		lineas.insert(8, ["FREGADERO", "plato sucio: suelta y mantén clic"])
	var fila := 13.5
	var alto := 34.0 + lineas.size() * fila
	var ancho := 238.0
	var alfa := 1.0
	if _turno_t >= 0.0:
		alfa = clampf(1.0 - _turno_t / GUIA_TRAS_INTRO, 0.0, 1.0)
	var caja := Rect2(8.0, (_lienzo.size.y - alto) * 0.5 + 6.0, ancho, alto)
	_lienzo.draw_rect(caja, Color(0.03, 0.03, 0.035, 0.85 * alfa))
	_lienzo.draw_rect(caja, Color(TINTA, 0.35 * alfa), false, 1.0)
	_lienzo.draw_string(_fuente, caja.position + Vector2(10, 17), "CONTROLES", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.78, 0.12, 0.12, alfa))
	var y := caja.position.y + 33.0
	for l in lineas:
		_lienzo.draw_string(_fuente, Vector2(caja.position.x + 10.0, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.85, 0.5, alfa))
		_lienzo.draw_string(_fuente, Vector2(caja.position.x + 92.0, y), l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(TINTA, alfa))
		y += fila
