class_name Bubble3D
extends Node3D

const COLORS := [
	Color(1.0, 0.25, 0.38),   # 0: Ruby Red
	Color(0.20, 0.78, 1.0),   # 1: Cyan Blue
	Color(0.25, 0.92, 0.48),  # 2: Emerald Green
	Color(1.0, 0.82, 0.18),   # 3: Solar Gold
	Color(0.75, 0.32, 1.0),   # 4: Neon Violet
	Color(1.0, 0.50, 0.16),   # 5: Tangerine
]

var color_index: int = 0
var grid_row: int = -1
var grid_col: int = -1
var is_falling: bool = false
var fall_velocity: Vector3 = Vector3.ZERO
var _mesh_instance: MeshInstance3D
var _core_instance: MeshInstance3D
var _base_scale: Vector3 = Vector3.ONE
var _bob_offset: float = 0.0

func _ready() -> void:
	_bob_offset = randf() * TAU
	_build_visual()

func _build_visual() -> void:
	_mesh_instance = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.46
	sphere.height = 0.92
	sphere.radial_segments = 24
	sphere.rings = 16
	_mesh_instance.mesh = sphere

	var mat := StandardMaterial3D.new()
	var c := get_color_value(color_index)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(c.r, c.g, c.b, 0.52)
	mat.metallic = 0.12
	mat.roughness = 0.02
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.02
	mat.rim_enabled = true
	mat.rim = 0.9
	mat.rim_tint = 0.75
	mat.refraction_enabled = true
	mat.refraction_scale = 0.08
	mat.emission_enabled = true
	mat.emission = c * 0.15
	mat.emission_energy_multiplier = 1.0
	_mesh_instance.material_override = mat
	add_child(_mesh_instance)

	# Inner rotating faceted gem core for advanced glass-marble depth
	_core_instance = MeshInstance3D.new()
	var core_gem := BoxMesh.new()
	core_gem.size = Vector3(0.32, 0.32, 0.32)
	_core_instance.mesh = core_gem
	_core_instance.rotation_degrees = Vector3(35.0, 45.0, 20.0)
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = c.lightened(0.35)
	core_mat.metallic = 0.7
	core_mat.roughness = 0.08
	core_mat.emission_enabled = true
	core_mat.emission = c
	core_mat.emission_energy_multiplier = 2.2
	_core_instance.material_override = core_mat
	add_child(_core_instance)

func set_color_index(idx: int) -> void:
	color_index = idx
	if _mesh_instance and _mesh_instance.material_override is StandardMaterial3D:
		var mat := _mesh_instance.material_override as StandardMaterial3D
		var c := get_color_value(idx)
		mat.albedo_color = Color(c.r, c.g, c.b, 0.52)
		mat.emission = c * 0.15
	if _core_instance and _core_instance.material_override is StandardMaterial3D:
		var cmat := _core_instance.material_override as StandardMaterial3D
		var c := get_color_value(idx)
		cmat.albedo_color = c.lightened(0.25)
		cmat.emission = c

static func get_color_value(idx: int) -> Color:
	return COLORS[clampi(idx, 0, COLORS.size() - 1)]

func _process(delta: float) -> void:
	if is_falling:
		fall_velocity.y -= 24.0 * delta
		position += fall_velocity * delta
		rotate_x(delta * 4.0)
		rotate_z(delta * 3.0)
		if position.y < -12.0:
			queue_free()
	else:
		# Subtle 3D breathing/bobbing + spinning inner gem
		var t := Time.get_ticks_msec() * 0.003 + _bob_offset
		_mesh_instance.scale = _base_scale * (1.0 + sin(t) * 0.025)
		if is_instance_valid(_core_instance):
			_core_instance.rotate_y(delta * 1.4)
			_core_instance.rotate_x(delta * 0.7)

func start_fall() -> void:
	is_falling = true
	fall_velocity = Vector3(randf_range(-2.5, 2.5), randf_range(2.0, 5.0), randf_range(-1.5, 1.5))

func pop_animate() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 1.35, 0.08)
	tw.tween_property(self, "scale", Vector3.ZERO, 0.08)
	tw.tween_callback(queue_free)
