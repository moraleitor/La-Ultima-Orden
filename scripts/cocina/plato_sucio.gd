class_name PlatoSucio
extends Node3D
## Plato que quedó en el mostrador cuando un cliente se fue (nivel 2).
## Hay que llevarlo al fregadero y lavarlo para tener otro plato limpio.

const LOZA: PackedScene = preload("res://assets/modelos/Cooking Assets/GLB/Plates/plate_001.glb")

var limpieza := 0.0          # 0 sucio, 1 limpio
var posicion_mesa := Vector3.ZERO   # donde lo dejó el cliente
var _manchas: Array[MeshInstance3D] = []
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group("plato_sucio")
	var loza := LOZA.instantiate() as Node3D
	loza.scale = Vector3.ONE * 0.06
	loza.position.y = 0.015
	add_child(loza)

	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.30, 0.11, 0.06)
	_material.roughness = 0.9
	var rng := RandomNumberGenerator.new()
	rng.seed = get_instance_id()
	for i in 6:
		var malla := SphereMesh.new()
		malla.radius = rng.randf_range(0.018, 0.04)
		malla.height = malla.radius * 0.5
		malla.material = _material
		var mancha := MeshInstance3D.new()
		mancha.mesh = malla
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.09)
		mancha.position = Vector3(cos(ang) * r, 0.045, sin(ang) * r)
		add_child(mancha)
		_manchas.append(mancha)

	var cuerpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.36, 0.05, 0.36)
	forma.shape = caja
	forma.position.y = 0.02
	cuerpo.add_child(forma)
	add_child(cuerpo)


func poner_limpieza(valor: float) -> void:
	limpieza = clampf(valor, 0.0, 1.0)
	for i in _manchas.size():
		var m := _manchas[i]
		# Las manchas se achican y desaparecen poco a poco.
		var s := clampf(1.0 - limpieza * (1.0 + i * 0.08), 0.0, 1.0)
		m.scale = Vector3.ONE * s
		m.visible = s > 0.02
