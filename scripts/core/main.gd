extends Node3D
## Arma los sistemas del núcleo y los conecta con la escena.
## Danna: tu escena va como hija de este nodo (o instanciada aquí).

## Noche que representa esta escena. Cada nivel usa sus propios ajustes (ver Niveles).
@export var nivel: int = 1

@onready var ambiente: AudioStreamPlayer = $Ambiente


func _enter_tree() -> void:
	# Antes de que nazcan los sistemas, para que lean los datos de esta noche.
	Niveles.seleccionar(nivel)


func detener_llanto() -> void:
	if ambiente.playing:
		ambiente.stop()

func _ready() -> void:
	var tension := TensionSystem.new()
	tension.name = "TensionSystem"
	add_child(tension)

	var pedidos := OrderManager.new()
	pedidos.name = "OrderManager"
	add_child(pedidos)

	var luz := LightController.new()
	luz.name = "LightController"
	luz.luz = $WorkLight
	add_child(luz)

	var audio := AudioController.new()
	audio.name = "AudioController"
	add_child(audio)

	var juego := GameManager.new()
	juego.name = "GameManager"
	add_child(juego)
