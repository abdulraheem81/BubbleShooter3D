class_name PopEffect
extends GPUParticles3D

static func spawn(parent: Node, pos: Vector3, color: Color) -> void:
	var fx := PopEffect.new()
	fx.position = pos
	fx.emitting = true
	fx.one_shot = true
	fx.explosiveness = 0.95
	fx.amount = 18
	fx.lifetime = 0.45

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
