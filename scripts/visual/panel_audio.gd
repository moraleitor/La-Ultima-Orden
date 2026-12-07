class_name PanelAudio
extends Control
## Panel de volumen (general, ambiente y efectos) en el mismo estilo oscuro del juego.
## Se usa en el menú principal y en el de pausa. W/S eligen la barra, A/D la mueven,
## el mouse también. Esc o Enter lo cierran.

signal cerrado

const COLOR_HUESO := Color(0.88, 0.84, 0.72)
const COLOR_SANGRE := Color(0.62, 0.05, 0.07)
const FILAS := [
	["GENERAL", "Master"],
	["AMBIENTE", "Ambiente"],
	["EFECTOS", "Efectos"],
]
const PASO := 0.1
const ANCHO := 360.0
const ALTO_FILA := 46.0
const ANCHO_BARRA := 210.0

var _fila := 0
var _barras: Array[Rect2] = []
var _arrastrando := -1
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if get_parent() is CanvasLayer:
		position = Vector2.ZERO
		size = get_viewport().get_visible_rect().size


func abrir() -> void:
	_fila = 0
	_arrastrando = -1
	visible = true
	grab_focus()


func cerrar() -> void:
	visible = false
	cerrado.emit()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		# Dentro de un CanvasLayer no hay padre Control: se ajusta a la ventana a mano.
		if get_parent() is CanvasLayer:
			size = get_viewport().get_visible_rect().size
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_W, KEY_UP:
			_fila = (_fila + FILAS.size() - 1) % FILAS.size()
		KEY_S, KEY_DOWN:
			_fila = (_fila + 1) % FILAS.size()
		KEY_A, KEY_LEFT:
			_mover(_fila, -PASO)
		KEY_D, KEY_RIGHT:
			_mover(_fila, PASO)
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
			cerrar()
		_:
			return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_arrastrando = _barra_en(event.position)
			if _arrastrando >= 0:
				_fila = _arrastrando
				_fijar_desde_x(_arrastrando, event.position.x)
		else:
			_arrastrando = -1
	elif event is InputEventMouseMotion and _arrastrando >= 0:
		_fijar_desde_x(_arrastrando, event.position.x)
	accept_event()


func _barra_en(p: Vector2) -> int:
	for i in _barras.size():
		if _barras[i].grow(10.0).has_point(p):
			return i
	return -1


func _fijar_desde_x(i: int, x: float) -> void:
	var r := _barras[i]
	var v := clampf((x - r.position.x) / r.size.x, 0.0, 1.0)
	Ajustes.poner(FILAS[i][1], snappedf(v, 0.05))


func _mover(i: int, delta: float) -> void:
	var bus: String = FILAS[i][1]
	Ajustes.poner(bus, snappedf(Ajustes.obtener(bus) + delta, 0.05))


func _draw() -> void:
	var fuente := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.8))
	var alto := 90.0 + FILAS.size() * ALTO_FILA + 40.0
	var caja := Rect2((size.x - ANCHO) * 0.5, (size.y - alto) * 0.5, ANCHO, alto)
	draw_rect(caja, Color(0.045, 0.04, 0.045, 0.97))
	draw_rect(caja, Color(COLOR_HUESO, 0.35), false, 1.5)
	for esquina in [caja.position, caja.position + Vector2(caja.size.x, 0), caja.position + Vector2(0, caja.size.y), caja.end]:
		draw_circle(esquina, 2.0, Color(COLOR_HUESO, 0.5))

	var titulo := "AUDIO"
	var tw := fuente.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(fuente, Vector2(caja.position.x + (caja.size.x - tw) * 0.5, caja.position.y + 40.0), titulo,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_SANGRE.lightened(0.1))

	_barras.clear()
	var y := caja.position.y + 78.0
	for i in FILAS.size():
		var enfocada := i == _fila
		var col := COLOR_HUESO if enfocada else Color(COLOR_HUESO, 0.5)
		draw_string(fuente, Vector2(caja.position.x + 24.0, y + 4.0), FILAS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		var barra := Rect2(caja.position.x + ANCHO - ANCHO_BARRA - 62.0, y - 8.0, ANCHO_BARRA, 12.0)
		_barras.append(barra)
		var v: float = Ajustes.obtener(FILAS[i][1])
		draw_rect(barra, Color(0.1, 0.1, 0.11))
		draw_rect(Rect2(barra.position, Vector2(barra.size.x * v, barra.size.y)), COLOR_SANGRE.lerp(COLOR_HUESO, 0.25) if enfocada else COLOR_SANGRE.darkened(0.2))
		draw_rect(barra, Color(COLOR_HUESO, 0.6 if enfocada else 0.25), false, 1.0)
		# El tirador de la barra.
		draw_rect(Rect2(barra.position.x + barra.size.x * v - 3.0, barra.position.y - 4.0, 6.0, barra.size.y + 8.0), col)
		draw_string(fuente, Vector2(barra.end.x + 10.0, y + 4.0), "%d%%" % roundi(v * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		y += ALTO_FILA

	var ayuda := "W / S elige  ·  A / D o mouse cambia  ·  Esc vuelve"
	var aw := fuente.get_string_size(ayuda, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(fuente, Vector2(caja.position.x + (caja.size.x - aw) * 0.5, caja.end.y - 16.0), ayuda,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(COLOR_HUESO, 0.4))
