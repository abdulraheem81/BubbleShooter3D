class_name PopEffect
extends GPUParticles3D

static func spawn(parent: Node, pos: Vector3, color: Color) -> void:
	var fx := PopEffect.new()
	fx.position = pos
	fx.emitting = true
	fx.one_shot = true
	fx.explosiveness = 0.95
	fx.amount = 28
	fx.lifetime = 0.55

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0, 0, 0)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 3.5
	pmat.initial_velocity_max = 7.5
	pmat.gravity = Vector3(0, -9.8, 0)
	pmat.scale_min = 0.08
	pmat.scale_max = 0.18
	pmat.color = color
	fx.process_material = pmat

	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	mesh.material = mat
	fx.draw_pass_1 = mesh

	parent.add_child(fx)
	fx.finished.connect(fx.queue_free)

static func spawn_confetti(parent: Node, pos: Vector3) -> void:
	var colors := [
		Color(1.0, 0.85, 0.2),
		Color(0.2, 0.85, 1.0),
		Color(1.0, 0.3, 0.75),
		Color(0.3, 0.95, 0.5),
	]
	for c in colors:
		var fx := PopEffect.new()
		fx.position = pos + Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.5), 0.5)
		fx.emitting = true
		fx.one_shot = true
		fx.explosiveness = 0.95
		fx.amount = 18
		fx.lifetime = 1.1

		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0, 1, 0)
		pmat.spread = 180.0
		pmat.initial_velocity_min = 4.0
		pmat.initial_velocity_max = 9.5
		pmat.gravity = Vector3(0, -7.5, 0)
		pmat.scale_min = 0.08
		pmat.scale_max = 0.2
		pmat.color = c
		fx.process_material = pmat

		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.45, 0.22, 0.08)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 2.4
		mesh.material = mat
		fx.draw_pass_1 = mesh

		parent.add_child(fx)
		fx.finished.connect(fx.queue_free)
