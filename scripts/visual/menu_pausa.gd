class_name MenuPausa
extends CanvasLayer
## Menú de pausa (Esc). Mismo estilo oscuro del selector de noches.
## GameManager decide cuándo se pausa; este menú solo escucha y se dibuja.

const COLOR_HUESO := Color(0.88, 0.84, 0.72)
const COLOR_SANGRE := Color(0.62, 0.05, 0.07)
const OPCIONES := ["SEGUIR", "AUDIO", "MENÚ PRINCIPAL", "SALIR DEL JUEGO"]
const ANCHO := 300.0
const ALTO_OPCION := 40.0

var _lienzo: Control
var _seleccion := 0
var _filas: Array[Rect2] = []
var _t := 0.0
var _gotas: Array[Vector3] = []     # x posición, y largo, z velocidad
var _saliendo := false
var _audio: PanelAudio


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_lienzo = Control.new()
	_lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_STOP
	_lienzo.draw.connect(_dibujar)
	_lienzo.gui_input.connect(_on_gui_input)
	add_child(_lienzo)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		_gotas.append(Vector3(rng.randf(), rng.randf_range(20.0, 110.0), rng.randf_range(0.15, 0.5)))
	_audio = PanelAudio.new()
	add_child(_audio)
	Events.pausa_cambiada.connect(_on_pausa)


func _on_pausa(en_pausa: bool) -> void:
	if en_pausa:
		_seleccion = 0
		_saliendo = false
		_audio.visible = false
		visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_lienzo.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _saliendo or _audio.visible or not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_W, KEY_UP:
			_seleccion = (_seleccion + OPCIONES.size() - 1) % OPCIONES.size()
		KEY_S, KEY_DOWN:
			_seleccion = (_seleccion + 1) % OPCIONES.size()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_elegir()


func _on_gui_input(event: InputEvent) -> void:
	if _saliendo or _audio.visible:
		return
	if event is InputEventMouseMotion:
		for i in _filas.size():
			if _filas[i].has_point(event.position):
				_seleccion = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _filas.size():
			if _filas[i].has_point(event.position):
				_seleccion = i
				_elegir()
	_lienzo.accept_event()


func _elegir() -> void:
	match _seleccion:
		0:
			get_tree().paused = false
			Events.pausa_cambiada.emit(false)
		1:
			_audio.abrir()
		2:
			_saliendo = true
			get_tree().paused = false
			Niveles.ir_al_menu()
		3:
			get_tree().quit()


func _dibujar() -> void:
	var tam := _lienzo.size
	var fuente := ThemeDB.fallback_font
	# Velo oscuro sobre la cocina, con los bordes más cerrados.
	_lienzo.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.0, 0.0, 0.0, 0.72))
	for i in 7:
		var m := 26.0 * (i + 1)
		_lienzo.draw_rect(Rect2(Vector2.ZERO, tam).grow(-m), Color(0.1, 0.0, 0.0, 0.035), false, 26.0)

	# Goteo de sangre que baja desde arriba.
	for g in _gotas:
		var x := g.x * tam.x
		var largo := g.y * (0.6 + 0.4 * sin(_t * g.z + g.x * 9.0))
		_lienzo.draw_line(Vector2(x, 0), Vector2(x, largo), Color(0.38, 0.0, 0.02, 0.8), 3.0)
		_lienzo.draw_circle(Vector2(x, largo), 3.6, Color(0.38, 0.0, 0.02, 0.8))

	# Título con parpadeo irregular.
	var parpadeo := 1.0
	if fmod(_t, 3.9) > 3.72 or fmod(_t, 6.1) > 5.97:
		parpadeo = 0.3 + 0.4 * absf(sin(_t * 55.0))
	var titulo := "PAUSA"
	var ts := 40
	var ancho := fuente.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	var pos := Vector2((tam.x - ancho) * 0.5, tam.y * 0.5 - 112.0)
	_lienzo.draw_string(fuente, pos + Vector2(2, 2), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(0, 0, 0, 0.9))
	_lienzo.draw_string(fuente, pos, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, COLOR_SANGRE * Color(1, 1, 1, parpadeo))
	var sub := "NOCHE %d  ·  %s" % [Niveles.nivel, Niveles.nombre_dificultad()]
	var sw := fuente.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_lienzo.draw_string(fuente, Vector2((tam.x - sw) * 0.5, pos.y + 24.0), sub,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(COLOR_HUESO, 0.5))

	# Opciones.
	_filas.clear()
	var y0 := tam.y * 0.5 - 52.0
	for i in OPCIONES.size():
		var r := Rect2((tam.x - ANCHO) * 0.5, y0 + i * (ALTO_OPCION + 10.0), ANCHO, ALTO_OPCION)
		_filas.append(r)
		var enfocada := i == _seleccion
		_lienzo.draw_rect(r, Color(0.045, 0.04, 0.045, 0.92))
		var borde := COLOR_SANGRE.lerp(COLOR_HUESO, 0.35) * Color(1, 1, 1, parpadeo) if enfocada else Color(COLOR_HUESO, 0.22)
		_lienzo.draw_rect(r, borde, false, 2.0 if enfocada else 1.0)
		for esquina in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
			_lienzo.draw_circle(esquina, 1.8, borde)
		var tx := OPCIONES[i] as String
		var tw := fuente.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var col := COLOR_HUESO if enfocada else Color(COLOR_HUESO, 0.5)
		_lienzo.draw_string(fuente, Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + 26.0), tx,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
		if enfocada:
			_lienzo.draw_string(fuente, Vector2(r.position.x + 14.0, r.position.y + 26.0), "›",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COLOR_SANGRE.lightened(0.2))

	var ayuda := "W / S o clic para elegir  ·  Enter acepta  ·  Esc para seguir"
	var aw := fuente.get_string_size(ayuda, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	_lienzo.draw_string(fuente, Vector2((tam.x - aw) * 0.5, tam.y - 28.0), ayuda,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(COLOR_HUESO, 0.35))
