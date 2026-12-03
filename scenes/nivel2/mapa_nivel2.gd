extends Node3D
## Pasillo de la noche 2: más ancho, más oscuro y con manchas de sangre.

const MANCHAS := [
	# posición (x, y, z), tamaño, rotación del piso/pared
	[Vector3(-1.2, 0.012, -3.5), 1.1, "piso"],
	[Vector3(0.8, 0.012, -6.2), 1.6, "piso"],
	[Vector3(-0.4, 0.012, -9.0), 2.0, "piso"],
	[Vector3(1.5, 0.012, -11.5), 1.3, "piso"],
	[Vector3(-3.5, 1.4, -4.5), 1.2, "pared_izq"],
	[Vector3(3.5, 1.1, -7.5), 1.5, "pared_der"],
	[Vector3(-3.5, 0.9, -10.0), 1.0, "pared_izq"],
]


func _ready() -> void:
	_poner_manchas()
	_poner_luz_roja_del_fondo()


func _poner_manchas() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.0, 0.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.35
	mat.metallic_specular = 0.8
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for m in MANCHAS:
		var cont := Node3D.new()
		cont.position = m[0]
		add_child(cont)
		# Un charco central y salpicaduras alrededor.
		for k in 7:
			var malla := QuadMesh.new()
			var lado: float = m[1] * rng.randf_range(0.15, 0.6) * (1.0 if k > 0 else 1.3)
			malla.size = Vector2(lado, lado * rng.randf_range(0.6, 1.2))
			malla.material = mat
			var mi := MeshInstance3D.new()
			mi.mesh = malla
			var radio: float = float(m[1]) * 0.45 * rng.randf() * (0.0 if k == 0 else 1.0)
			var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * radio
			match m[2]:
				"piso":
					mi.rotation = Vector3(-PI / 2.0, 0.0, rng.randf() * TAU)
					mi.position = Vector3(off.x, 0.0, off.y)
				"pared_izq":
					mi.rotation = Vector3(0.0, PI / 2.0, 0.0)
					mi.position = Vector3(0.0, off.y, off.x)
				_:
					mi.rotation = Vector3(0.0, -PI / 2.0, 0.0)
					mi.position = Vector3(0.0, off.y, off.x)
			cont.add_child(mi)


func _poner_luz_roja_del_fondo() -> void:
	# Una luz roja débil al fondo: el pasillo parece más largo y más malo.
	var luz := OmniLight3D.new()
	luz.position = Vector3(0.0, 1.4, -14.5)
	luz.light_color = Color(0.9, 0.05, 0.03)
	luz.light_energy = 0.9
	luz.omni_range = 6.0
	add_child(luz)
