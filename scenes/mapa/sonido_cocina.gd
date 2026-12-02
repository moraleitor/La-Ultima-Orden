
extends AudioStreamPlayer


# Comienza cuando se coloca comida en la hornilla.
# Suena mientras el ingrediente se cocina.
# Se detiene al cocinarse, retirarse o reiniciarse.


@onready var hornilla: Node = get_parent()

var _apagon_activo: bool = false


func _ready() -> void:
	# No reproducir automaticamente.
	autoplay = false

	# Comprobar que exista un MP3.
	if stream == null:
		push_warning(
			"[COCINA] Falta asignar Food_sizzling_5.mp3."
		)
		set_process(false)
		return

	# Comprobar que el padre sea la hornilla.
	if hornilla.name != "Hornilla":
		push_warning(
			"[COCINA] SonidoCocina debe estar dentro de Hornilla."
		)
		set_process(false)
		return

	# Preparar el MP3 para que se repita.
	# Duplicarlo evita modificar el recurso original.
	if stream is AudioStreamMP3:
		var audio_bucle := stream.duplicate() as AudioStreamMP3
		audio_bucle.loop = true
		stream = audio_bucle

	# Escuchar los eventos de apagón y reinicio.
	Events.apagon_iniciado.connect(_on_apagon)
	Events.intento_iniciado.connect(_on_reinicio)

	print("[COCINA] Sonido de coccion preparado.")


func _process(_delta: float) -> void:
	# No reproducir durante el apagón.
	if _apagon_activo:
		_detener_sonido()
		return

	# Comprobar que la hornilla no esté bloqueada.
	if hornilla.get("bloqueada") == true:
		_detener_sonido()
		return

	# Obtener el ingrediente que tiene la hornilla.
	var comida: Variant = hornilla.get("ingrediente")

	if comida == null or not is_instance_valid(comida):
		_detener_sonido()
		return

	# Consultar cuánto tiempo lleva cocinándose.
	var tiempo_actual: float = float(
		hornilla.get("tiempo")
	)

	# Reproducir mientras no hayan pasado 7 segundos.
	if tiempo_actual < Config.COCCION_SEGUNDOS:
		_iniciar_sonido()
	else:
		_detener_sonido()



# COMENZAR EL CHISPORROTEO

func _iniciar_sonido() -> void:
	# Evitar reiniciar el MP3 en cada fotograma.
	if playing:
		return

	play(0.0)

	print("[COCINA] Comenzo el sonido de fritura.")



# DETENER EL CHISPORROTEO


func _detener_sonido() -> void:
	if playing:
		stop()

		print("[COCINA] Sonido de fritura detenido.")



# APAGON


func _on_apagon() -> void:
	_apagon_activo = true
	_detener_sonido()



# REINICIO


func _on_reinicio() -> void:
	_apagon_activo = false
	_detener_sonido()

	print("[COCINA] Audio de hornilla reiniciado.")
