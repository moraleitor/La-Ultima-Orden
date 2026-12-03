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


func _process(_delta: float) -> void:
	_lienzo.queue_redraw()


func _dibujar() -> void:
	var avisos: Array = _avisos_activos()
	var centro := _lienzo.size * 0.5
	var y := centro.y + DESPLAZAMIENTO_Y
	for a in avisos:
		_dibujar_aviso(Vector2(centro.x - ANCHO * 0.5, y), a)
		y += SEPARACION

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
					var margen := maxf(Config.QUEMADO_SEGUNDOS - _hornilla.tiempo, 0.0)
					var total := maxf(Config.QUEMADO_SEGUNDOS - Config.COCCION_SEGUNDOS, 0.01)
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
