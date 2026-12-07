class_name MenuNiveles
extends Control
## Selector de noches, en el mismo estilo oscuro del juego.
## La noche 2 aparece con un candado y solo se abre cuando se gana la noche 1.

const COLOR_HUESO := Color(0.88, 0.84, 0.72)
const COLOR_SANGRE := Color(0.62, 0.05, 0.07)
const COLOR_FONDO_TARJETA := Color(0.045, 0.04, 0.045)
const ANCHO_TARJETA := 190.0
const ALTO_TARJETA := 170.0
const SEPARACION := 36.0

var _seleccion := 0               # índice de la tarjeta enfocada
var _tarjetas: Array[Rect2] = []
var _t := 0.0
var _parpadeo := 1.0
var _mensaje := ""
var _mensaje_t := 0.0
var _sacudida := 0.0
var _entrando := false
var _audio: PanelAudio
var _modo := 0                    # 0 elegir noche, 1 elegir dificultad
var _dif_sel := 1
var _dif_tarjetas: Array[Rect2] = []
var _fundido := 1.0               # 1 = negro, entra de la oscuridad


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_calcular_tarjetas()
	# Enfoca la última noche disponible.
	for i in Niveles.cantidad():
		if Niveles.desbloqueado(i + 1):
			_seleccion = i
	resized.connect(_calcular_tarjetas)
	_audio = PanelAudio.new()
	add_child(_audio)


func _calcular_tarjetas() -> void:
	_tarjetas.clear()
	var n := Niveles.cantidad()
	var total := n * ANCHO_TARJETA + (n - 1) * SEPARACION
	var x0 := (size.x - total) * 0.5
	var y0 := size.y * 0.5 - ALTO_TARJETA * 0.5 + 18.0
	for i in n:
		_tarjetas.append(Rect2(x0 + i * (ANCHO_TARJETA + SEPARACION), y0, ANCHO_TARJETA, ALTO_TARJETA))


func _process(delta: float) -> void:
	_t += delta
	# Parpadeo irregular, como un fluorescente que se muere.
	_parpadeo = 1.0
	if fmod(_t, 4.3) > 4.1 or fmod(_t, 7.7) > 7.55:
		_parpadeo = 0.35 + 0.4 * absf(sin(_t * 60.0))
	_sacudida = maxf(0.0, _sacudida - delta * 3.0)
	_mensaje_t = maxf(0.0, _mensaje_t - delta)
	_fundido = maxf(0.0, _fundido - delta * 0.9)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _entrando or _audio.visible:
		return
	if _modo == 1:
		if event is InputEventMouseMotion:
			for i in _dif_tarjetas.size():
				if _dif_tarjetas[i].has_point(event.position):
					_dif_sel = i
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for i in _dif_tarjetas.size():
				if _dif_tarjetas[i].has_point(event.position):
					_dif_sel = i
					_empezar()
		return
	if event is InputEventMouseMotion:
		for i in _tarjetas.size():
			if _tarjetas[i].has_point(event.position):
				_seleccion = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _tarjetas.size():
			if _tarjetas[i].has_point(event.position):
				_seleccion = i
				_elegir()


func _unhandled_key_input(event: InputEvent) -> void:
	if _entrando or _audio.visible or not (event is InputEventKey and event.pressed):
		return
	if _modo == 1:
		match event.keycode:
			KEY_A, KEY_LEFT:
				_dif_sel = maxi(_dif_sel - 1, 0)
			KEY_D, KEY_RIGHT:
				_dif_sel = mini(_dif_sel + 1, Niveles.DIFICULTADES.size() - 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_empezar()
			KEY_V:
				_audio.abrir()
			KEY_ESCAPE, KEY_BACKSPACE:
				_modo = 0
		return
	match event.keycode:
		KEY_V:
			_audio.abrir()
		KEY_A, KEY_LEFT:
			_seleccion = maxi(_seleccion - 1, 0)
		KEY_D, KEY_RIGHT:
			_seleccion = mini(_seleccion + 1, Niveles.cantidad() - 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_elegir()
		KEY_ESCAPE:
			get_tree().quit()


func _elegir() -> void:
	var n := _seleccion + 1
	if not Niveles.desbloqueado(n):
		_mensaje = "Termina la noche %d para abrir esta puerta." % (n - 1)
		_mensaje_t = 2.5
		_sacudida = 1.0
		return
	# La noche está abierta: se pasa a elegir la dificultad.
	_modo = 1
	_dif_sel = Niveles.dificultad
	_calcular_dificultades()


func _empezar() -> void:
	if _entrando:
		return
	_entrando = true
	Niveles.dificultad = _dif_sel
	Niveles.guardar()
	Niveles.ir_a(_seleccion + 1)


func _calcular_dificultades() -> void:
	_dif_tarjetas.clear()
	var n := Niveles.DIFICULTADES.size()
	var ancho := 138.0
	var sep := 14.0
	var total := n * ancho + (n - 1) * sep
	var x0 := (size.x - total) * 0.5
	for i in n:
		_dif_tarjetas.append(Rect2(x0 + i * (ancho + sep), size.y * 0.5 - 70.0, ancho, 150.0))


func _draw() -> void:
	var fuente := ThemeDB.fallback_font
	# Fondo casi negro con un resplandor rojo muy bajo en el centro.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.01, 0.012))
	for i in 6:
		var r := size.x * (0.55 - i * 0.07)
		draw_circle(size * Vector2(0.5, 0.55), r, Color(0.25, 0.01, 0.02, 0.025))

	# Título
	var titulo := "LA ÚLTIMA ORDEN"
	var tam := 34
	var ancho := fuente.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos := Vector2((size.x - ancho) * 0.5, 62.0)
	draw_string(fuente, pos + Vector2(2, 2), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.9))
	draw_string(fuente, pos, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, COLOR_SANGRE * Color(1, 1, 1, _parpadeo))
	if _modo == 1:
		_texto_centrado("NOCHE %d  ·  elige la dificultad" % (_seleccion + 1), 86.0, 12, Color(COLOR_HUESO, 0.6))
		if _dif_tarjetas.is_empty():
			_calcular_dificultades()
		for i in _dif_tarjetas.size():
			_dibujar_dificultad(i)
		var pulso_d := 0.55 + 0.45 * absf(sin(_t * 2.2))
		_texto_centrado("PRESIONA ENTER PARA EMPEZAR", size.y - 50.0, 15, Color(COLOR_HUESO, pulso_d))
		_texto_centrado("A / D o clic: dificultad   ·   Enter: empezar   ·   Esc: volver", size.y - 22.0, 10, Color(COLOR_HUESO, 0.55))
		if _fundido > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _fundido))
		return
	_texto_centrado("Elige tu noche", 86.0, 12, Color(COLOR_HUESO, 0.6))

	for i in _tarjetas.size():
		_dibujar_tarjeta(i)

	if _mensaje_t > 0.0:
		_texto_centrado(_mensaje, size.y - 72.0, 11, Color(0.75, 0.12, 0.12, minf(_mensaje_t, 1.0)))
	# Instrucción grande para empezar, que no quede duda de qué tecla usar.
	var pulso := 0.55 + 0.45 * absf(sin(_t * 2.2))
	var n_sel := _seleccion + 1
	if Niveles.desbloqueado(n_sel):
		_texto_centrado("PRESIONA ENTER PARA EMPEZAR", size.y - 50.0, 15, Color(COLOR_HUESO, pulso))
	_texto_centrado("A / D o clic: elegir noche   ·   Enter: empezar   ·   V: audio   ·   Esc: salir", size.y - 22.0, 10, Color(COLOR_HUESO, 0.55))

	if _fundido > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _fundido))


const COLORES_DIF := [
	Color(0.55, 0.78, 0.5),
	Color(0.88, 0.84, 0.72),
	Color(0.92, 0.55, 0.2),
	Color(0.78, 0.06, 0.08),
]


func _dibujar_dificultad(i: int) -> void:
	var d: Dictionary = Niveles.DIFICULTADES[i]
	var enfocada := i == _dif_sel
	var color: Color = COLORES_DIF[i]
	var r := _dif_tarjetas[i]
	var pesadilla := i == Niveles.DIFICULTADES.size() - 1
	if pesadilla and enfocada:
		r.position += Vector2(sin(_t * 61.0), cos(_t * 53.0)) * 1.2
	draw_rect(r, Color(0.045, 0.04, 0.045) if not pesadilla else Color(0.07, 0.02, 0.025))
	var brillo := _parpadeo if (enfocada and pesadilla) else 1.0
	draw_rect(r, Color(color, (0.95 if enfocada else 0.3) * brillo), false, 2.0 if enfocada else 1.0)
	for esquina in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
		draw_circle(esquina, 2.0, Color(color, 0.8 if enfocada else 0.3))
	var col_texto := Color(color, 1.0 if enfocada else 0.55)
	_texto_en(r, d.nombre, 34.0, 14 if i < 3 else 13, col_texto)
	var lineas: PackedStringArray = (d.desc as String).split("\n")
	for k in lineas.size():
		_texto_en(r, lineas[k], 60.0 + k * 12.0, 8, Color(COLOR_HUESO, 0.8 if enfocada else 0.45))
	# Resumen de qué cambia, en cifras sencillas.
	var y := 100.0
	_texto_en(r, "Paciencia  x%.2f" % float(d.plazo), y, 8, Color(COLOR_HUESO, 0.6 if enfocada else 0.35))
	_texto_en(r, "Ritmo  x%.2f" % (1.0 / float(d.llegada)), y + 12.0, 8, Color(COLOR_HUESO, 0.6 if enfocada else 0.35))
	_texto_en(r, "Recuperas vida: %d" % int(d.racha), y + 24.0, 8, Color(COLOR_HUESO, 0.6 if enfocada else 0.35))


func _dibujar_tarjeta(i: int) -> void:
	var fuente := ThemeDB.fallback_font
	var n := i + 1
	var datos := Niveles.datos(n)
	var abierta := Niveles.desbloqueado(n)
	var enfocada := i == _seleccion
	var r := _tarjetas[i]
	if enfocada and not abierta:
		r.position.x += sin(_t * 70.0) * 4.0 * _sacudida

	draw_rect(r, COLOR_FONDO_TARJETA if abierta else Color(0.025, 0.025, 0.03))
	var borde := COLOR_HUESO if enfocada else Color(COLOR_HUESO, 0.25)
	if enfocada and abierta:
		borde = COLOR_SANGRE.lerp(COLOR_HUESO, 0.35) * Color(1, 1, 1, _parpadeo)
	if not abierta:
		borde = Color(0.35, 0.3, 0.3, 0.9 if enfocada else 0.4)
	draw_rect(r, borde, false, 2.0 if enfocada else 1.0)
	# Esquinas rotas, para que parezca un cartel viejo.
	for esquina in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
		draw_circle(esquina, 2.0, borde)

	var color_texto := COLOR_HUESO if abierta else Color(COLOR_HUESO, 0.3)
	_texto_en(r, datos.nombre, 40.0, 22, color_texto)
	_texto_en(r, datos.subtitulo, 60.0, 9, Color(color_texto, 0.7))

	if abierta:
		var hecho: bool = Niveles.completados.get(n, false)
		_texto_en(r, "8 PM  →  6 AM", 112.0, 11, Color(COLOR_HUESO, 0.75))
		_texto_en(r, "COMPLETADA" if hecho else "DISPONIBLE", 140.0, 10,
			Color(0.55, 0.75, 0.5, 0.9) if hecho else Color(COLOR_SANGRE.lightened(0.25), 0.9))
	else:
		_dibujar_candado(r.get_center() + Vector2(0, 12.0), enfocada)
		_texto_en(r, "BLOQUEADA", 148.0, 10, Color(0.55, 0.2, 0.2, 0.9))


func _dibujar_candado(c: Vector2, enfocado: bool) -> void:
	var metal := Color(0.5, 0.48, 0.45) if enfocado else Color(0.32, 0.31, 0.3)
	# Arco del grillete
	draw_arc(c + Vector2(0, -8), 11.0, PI, TAU, 18, metal, 3.0, true)
	draw_line(c + Vector2(-11, -8), c + Vector2(-11, 0), metal, 3.0)
	draw_line(c + Vector2(11, -8), c + Vector2(11, 0), metal, 3.0)
	# Cuerpo
	draw_rect(Rect2(c + Vector2(-17, 0), Vector2(34, 26)), metal.darkened(0.25))
	draw_rect(Rect2(c + Vector2(-17, 0), Vector2(34, 26)), metal, false, 2.0)
	# Ojo de la cerradura
	draw_circle(c + Vector2(0, 10), 3.5, Color(0.02, 0.02, 0.02))
	draw_rect(Rect2(c + Vector2(-1.5, 11), Vector2(3, 8)), Color(0.02, 0.02, 0.02))


func _texto_en(r: Rect2, texto: String, y: float, tam: int, color: Color) -> void:
	var fuente := ThemeDB.fallback_font
	var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(fuente, Vector2(r.position.x + (r.size.x - ancho) * 0.5, r.position.y + y), texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


func _texto_centrado(texto: String, y: float, tam: int, color: Color) -> void:
	var fuente := ThemeDB.fallback_font
	var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(fuente, Vector2((size.x - ancho) * 0.5, y), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
