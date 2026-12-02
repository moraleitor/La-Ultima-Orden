
extends AudioStreamPlayer

# LA ULTIMA ORDEN
# SONIDO DE AGARRAR INGREDIENTES
#
# Suena al recoger una papa, cebolla
# o zanahoria.
#
# No suena al recoger el plato.
# No suena al simplemente mirar la comida.
# No modifica las mecanicas de DragController.


@onready var controlador: DragController = (
	get_parent() as DragController
)

# Recuerda si ya se estaba sosteniendo comida.
var _estaba_agarrando: bool = false


func _ready() -> void:
	autoplay = false

	# Verificar la ubicacion del reproductor.
	if controlador == null:
		push_error(
			"[AGARRAR] SonidoAgarrar debe ser hijo de DragController."
		)
		set_physics_process(false)
		return

	# Comprobar que tenga el audio.
	if stream == null:
		push_warning(
			"[AGARRAR] Falta asignar el MP3."
		)

	# Limpiar el sonido cuando reinicie.
	Events.intento_iniciado.connect(_reiniciar)

	# Detenerlo durante el susto.
	Events.apagon_iniciado.connect(_reiniciar)

	print("[AGARRAR] Sistema de audio preparado.")


func _physics_process(_delta: float) -> void:
	# Detectar si el controlador sostiene comida.
	var agarrando_ingrediente: bool = (
		is_instance_valid(controlador.arrastrando)
	)

	# Reproducir solo al comenzar un nuevo agarre.
	if agarrando_ingrediente and not _estaba_agarrando:
		if not controlador.bloqueado:
			_reproducir_agarrar()

	# Actualizar el estado para no repetir
	# el sonido durante todo el arrastre.
	_estaba_agarrando = agarrando_ingrediente


func _reproducir_agarrar() -> void:
	if stream == null:
		return

	# Reiniciar el efecto si fuera necesario.
	stop()
	play(0.0)

	print("[AGARRAR] Ingrediente recogido. Sonido reproducido.")


func _reiniciar() -> void:
	_estaba_agarrando = false

	if playing:
		stop()
