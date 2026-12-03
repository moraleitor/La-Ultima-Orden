class_name Plato
extends Node3D
## Plato de dos espacios (M2, M5). Solo entran ingredientes cocidos y sin quemar.

const SOPA: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/bowl-soup.glb"
)
const PAPAS_FRITAS: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/fries.glb"
)
const ENSALADA: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/salad.glb"
)
const ESTOFADO: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/pan-stew.glb"
)
const GUISO: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/pot-stew.glb"
)
const BROCHETA: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/skewer-vegetables.glb"
)
const ENSALADA_EN_PLATO: PackedScene = preload(
	"res://assets/modelos/kenney_food-kit/Models/GLB format/plate-sauerkraut.glb"
)

var contenido: Array[Ingrediente] = []
var _presentacion: Node3D

# Nivel 2: sin plato limpio no se puede servir. En el nivel 1 siempre está disponible.
var disponible := true:
	set(valor):
		disponible = valor
		if is_instance_valid(_loza):
			_loza.visible = valor
		if not valor:
			if is_instance_valid(_presentacion):
				_presentacion.hide()
				_presentacion.queue_free()
				_presentacion = null
			for ing in contenido:
				ing.queue_free()
			contenido.clear()

@onready var _loza := get_node_or_null("Loza") as Node3D


func _ready() -> void:
	Events.intento_iniciado.connect(vaciar)


func recibir(ing: Ingrediente) -> bool:
	if not disponible or contenido.size() >= Config.CAPACIDAD_PLATO or ing.estado != Ingrediente.Estado.COCIDO:
		return false
	contenido.append(ing)
	_actualizar_presentacion()
	return true


func nombres() -> Array:
	var lista: Array = []
	for ing in contenido:
		lista.append(ing.nombre)
	return lista


func entregar(indice_cliente: int) -> void:
	# Gabriela solo avisa; OrderManager compara el plato con el pedido (M5).
	if contenido.is_empty():
		return
	Events.entrega_intentada.emit(indice_cliente, nombres())
	vaciar()       # cualquier entrega vacía el plato


func vaciar() -> void:
	for ing in contenido:
		ing.hide()
		ing.queue_free()
	contenido.clear()
	_actualizar_presentacion()


func _actualizar_presentacion() -> void:
	if is_instance_valid(_presentacion):
		_presentacion.hide()
		_presentacion.queue_free()
		_presentacion = null

	# Ordena una copia para reconocer las mezclas en cualquier orden.
	var ingredientes := nombres()
	ingredientes.sort()
	var receta := "+".join(PackedStringArray(ingredientes))

	var modelo: PackedScene
	var escala := 0.52

	# Los platillos extra de cada noche (nivel 2) salen de Niveles; si no hay, se usan los de siempre.
	var extra := Niveles.receta(receta)
	if not extra.is_empty():
		modelo = load("res://assets/modelos/kenney_food-kit/Models/GLB format/%s.glb" % extra[0]) as PackedScene
		escala = float(extra[1])
	else:
		match receta:
			"zanahoria", "zanahoria+zanahoria":
				modelo = SOPA
			"papa", "papa+papa":
				modelo = PAPAS_FRITAS
				escala = 0.62
			"cebolla":
				modelo = ENSALADA
			"papa+zanahoria":
				modelo = ESTOFADO
				escala = 0.40
			"cebolla+papa":
				modelo = GUISO
				escala = 0.36
			"cebolla+zanahoria":
				modelo = BROCHETA
				escala = 0.40
			"cebolla+cebolla":
				modelo = ENSALADA_EN_PLATO
				escala = 0.34

	if is_instance_valid(_loza):
		_loza.show()

	# Oculta los trozos cuando hay un modelo preparado. La receta sigue en contenido.
	for ing in contenido:
		ing.visible = modelo == null

	if modelo == null:
		return

	_presentacion = modelo.instantiate() as Node3D
	_presentacion.position.y = 0.06
	_presentacion.scale = Vector3.ONE * escala
	add_child(_presentacion)
