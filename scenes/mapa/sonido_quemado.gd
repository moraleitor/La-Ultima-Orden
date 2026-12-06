
extends AudioStreamPlayer


# Se activa cuando la hornilla quema un ingrediente.
# Se repite mientras la comida siga en la hornilla.


@export_category("Configuracion del sonido")

@export_range(0.0, 3.0, 0.1)
var inicio_audio: float = 1.9


@onready var hornilla: Node = get_parent()

var _quemado_activo: bool = false


func _ready() -> void:
	autoplay = false
	stream_paused = false

	if stream == null:
		push_warning(
			"[QUEMADO] Falta asignar el audio."
		)

	# Preparar una copia del MP3 en bucle.
	if stream is AudioStreamMP3:
		var audio_bucle := stream.duplicate() as AudioStreamMP3

		audio_bucle.loop = true

		# Evita repetir el silencio inicial.
		audio_bucle.loop_offset = inicio_audio

		stream = audio_bucle

	# Detectar cuando la comida se quema.
	Events.ingrediente_quemado.connect(
		_on_ingrediente_quemado
	)

	# Detener durante eventos de cierre de partida.
	Events.intento_iniciado.connect(_reiniciar)
	Events.apagon_iniciado.connect(_reiniciar)
	Events.amanecer_iniciado.connect(_reiniciar)

	print("[QUEMADO] Audio continuo preparado.")


func _process(_delta: float) -> void:
	# No hacer comprobaciones mientras no haya
	# un ingrediente quemado.
	if not _quemado_activo:
		return

	# Consultar el ingrediente de la hornilla.
	var comida: Variant = hornilla.get("ingrediente")

	# Si se descarto con clic derecho,
	# el ingrediente ya no existe en la hornilla.
	if comida == null or not is_instance_valid(comida):
		_detener_quemado()
		return

	# Si el jugador retiro el ingrediente
	# y fue trasladado a otra estacion.
	if comida is Node:
		if (comida as Node).get_parent() != hornilla:
			_detener_quemado()
			return


# DETECTAR INGREDIENTE QUEMADO


func _on_ingrediente_quemado(estacion: Node) -> void:
	# Ignorar eventos de otras estaciones.
	if estacion != hornilla:
		return

	if stream == null:
		push_warning(
			"[QUEMADO] No hay archivo MP3."
		)
		return

	# Marcar que hay comida quemada.
	_quemado_activo = true

	# Reproducir una sola vez la orden de inicio.
	# El MP3 se repetira automaticamente.
	if not playing:
		play(inicio_audio)

	print(
		"[QUEMADO] Comida quemada: sonido continuo iniciado."
	)

# DETENER AL RETIRAR O DESCARTAR


func _detener_quemado() -> void:
	if not _quemado_activo and not playing:
		return

	_quemado_activo = false

	if playing:
		stop()

	print(
		"[QUEMADO] Ingrediente retirado. Sonido detenido."
	)



# REINICIO Y APAGON


func _reiniciar() -> void:
	_detener_quemado()
