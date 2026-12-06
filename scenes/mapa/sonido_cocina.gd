
extends AudioStreamPlayer



@onready var hornilla: Node = get_parent()

var _apagon_activo: bool = false


func _ready() -> void:
	autoplay = false

	if stream == null:
		push_warning(
			"[COCINA] Falta asignar Food_sizzling_5.mp3."
		)
		set_process(false)
		return

	if hornilla.name != "Hornilla":
		push_warning(
			"[COCINA] SonidoCocina debe estar dentro de Hornilla."
		)
		set_process(false)
		return

	# Repetir el audio mientras siga cocinando.
	if stream is AudioStreamMP3:
		var audio_bucle := stream.duplicate() as AudioStreamMP3
		audio_bucle.loop = true
		stream = audio_bucle

	Events.apagon_iniciado.connect(_on_apagon)
	Events.intento_iniciado.connect(_on_reinicio)

	print("[COCINA] Sonido de coccion preparado.")


func _process(_delta: float) -> void:
	# Detener durante el apagon.
	if _apagon_activo:
		_detener_sonido()
		return

	# Detener si la cocina esta bloqueada.
	if hornilla.get("bloqueada") == true:
		_detener_sonido()
		return

	var comida: Variant = hornilla.get("ingrediente")

	# Detener si retiramos o descartamos el ingrediente.
	if comida == null or not is_instance_valid(comida):
		_detener_sonido()
		return

	# Consultar el tiempo de coccion.
	var tiempo_actual: float = float(
		hornilla.get("tiempo")
	)

	# Detener inmediatamente si el ingrediente
	# ya esta marcado como QUEMADO.
	if comida is Ingrediente:
		if comida.estado == Ingrediente.Estado.QUEMADO:
			_detener_sonido()
			return

	# NUEVO:
	# Mantener el sonido durante el estado A PUNTO.
	# Solo detenerlo al llegar a los 11 segundos.
	if tiempo_actual < Config.QUEMADO_SEGUNDOS:
		_iniciar_sonido()
	else:
		_detener_sonido()


func _iniciar_sonido() -> void:
	if playing:
		return

	play(0.0)

	print("[COCINA] Comenzo el sonido de fritura.")


func _detener_sonido() -> void:
	if playing:
		stop()

		print("[COCINA] Sonido de fritura detenido.")


func _on_apagon() -> void:
	_apagon_activo = true
	_detener_sonido()


func _on_reinicio() -> void:
	_apagon_activo = false
	_detener_sonido()

	print("[COCINA] Audio de hornilla reiniciado.")
