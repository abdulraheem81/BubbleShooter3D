class_name PopEffect
extends RefCounted
## Static VFX library: bursts, sparks, glass shards, shockwaves,
## light flashes, trails and confetti. All materials/meshes are shared.

const SH_SPRITE := preload("res://shaders/fx_sprite.gdshader")
const SH_SHARD := preload("res://shaders/fx_shard.gdshader")
const SH_SHOCK := preload("res://shaders/shockwave.gdshader")

const MAX_BURSTS_PER_FRAME := 10

static var _soft_mat: ShaderMaterial
static var _glow_mat: ShaderMaterial
static var _streak_mat: ShaderMaterial
static var _mist_mat: ShaderMaterial
static var _trail_mat: ShaderMaterial
static var _shard_mat: ShaderMaterial
static var _confetti_mat: ShaderMaterial
static var _shock_mat: ShaderMaterial
static var _quad: QuadMesh
static var _streak_quad: QuadMesh
static var _shard_mesh: PrismMesh
static var _confetti_mesh: QuadMesh
static var _fade_ramp: GradientTexture1D
static var _shrink_curve: CurveTexture
static var _late_shrink: CurveTexture
static var _grow_curve: CurveTexture
static var _rainbow: GradientTexture1D
static var _frame_id: int = -1
static var _frame_count: int = 0

static func _sprite_mat(mode: int, intensity: float, softness: float, core: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_SPRITE
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("softness", softness)
	m.set_shader_parameter("core_amount", core)
	return m

static func make_gradient(colors: Array, offsets: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	var ct := CurveTexture.new()
	ct.curve = c
	return ct

static func _init_shared() -> void:
	if _soft_mat != null:
		return
	_soft_mat = _sprite_mat(0, 2.2, 1.6, 0.6)
	_glow_mat = _sprite_mat(0, 1.5, 2.4, 0.8)
	_streak_mat = _sprite_mat(1, 2.6, 1.1, 0.7)
	_mist_mat = _sprite_mat(0, 0.18, 1.2, 0.0)
	_trail_mat = _sprite_mat(0, 2.2, 1.6, 0.6)
	_shard_mat = ShaderMaterial.new()
	_shard_mat.shader = SH_SHARD
	_shard_mat.set_shader_parameter("emission_strength", 0.7)
	_confetti_mat = ShaderMaterial.new()
	_confetti_mat.shader = SH_SHARD
	_confetti_mat.set_shader_parameter("emission_strength", 0.7)
	_shock_mat = ShaderMaterial.new()
	_shock_mat.shader = SH_SHOCK
	_quad = QuadMesh.new()
	_quad.size = Vector2(1, 1)
	_streak_quad = QuadMesh.new()
	_streak_quad.size = Vector2(0.09, 0.8)
	_shard_mesh = PrismMesh.new()
	_shard_mesh.size = Vector3(0.16, 0.24, 0.05)
	_confetti_mesh = QuadMesh.new()
	_confetti_mesh.size = Vector2(0.2, 0.11)
	_fade_ramp = make_gradient([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)], [0.0, 0.45, 1.0])
	_shrink_curve = _curve([Vector2(0, 1), Vector2(1, 0)])
	_late_shrink = _curve([Vector2(0, 1), Vector2(0.75, 1), Vector2(1, 0)])
	_grow_curve = _curve([Vector2(0, 0.35), Vector2(1, 1)])
	_rainbow = make_gradient([
		Color(1.0, 0.25, 0.4), Color(1.0, 0.8, 0.2), Color(0.25, 0.95, 0.5),
		Color(0.2, 0.75, 1.0), Color(0.75, 0.35, 1.0)], [0.0, 0.25, 0.5, 0.75, 1.0])

static func _budget_ok() -> bool:
	var f := Engine.get_process_frames()
	if f != _frame_id:
		_frame_id = f
		_frame_count = 0
	_frame_count += 1
	return _frame_count <= MAX_BURSTS_PER_FRAME

static func _emit(parent: Node, pos: Vector3, pm: ParticleProcessMaterial, mesh: Mesh, mat: Material,
		amount: int, lifetime: float, explosiveness: float = 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = explosiveness
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.material_override = mat
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-10, -10, -6), Vector3(20, 20, 12))
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(lifetime + 0.6).timeout.connect(p.queue_free)
	return p

static func _flash_sprite(parent: Node, pos: Vector3, color: Color, size: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = _glow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0, 0.6)
	mi.scale = Vector3.ONE * size * 0.35
	mi.set_instance_shader_parameter("tint", Color(color.r, color.g, color.b, 1.0))
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a: float): mi.set_instance_shader_parameter("tint", Color(color.r, color.g, color.b, a)), 1.0, 0.0, dur)
	tw.chain().tween_callback(mi.queue_free)

static func _sparks(parent: Node, pos: Vector3, color: Color, amount: int, vmin: float, vmax: float,
		dir: Vector3 = Vector3.UP, spread: float = 180.0) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, -7, 0)
	pm.damping_min = 4.0
	pm.damping_max = 7.0
	pm.particle_flag_align_y = true
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.scale_curve = _shrink_curve
	pm.color = color.lightened(0.3)
	pm.color_ramp = _fade_ramp
	_emit(parent, pos, pm, _streak_quad, _streak_mat, amount, 0.45)

static func _glitter(parent: Node, pos: Vector3, color: Color, amount: int, power: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 2.0 * power
	pm.initial_velocity_max = 6.5 * power
	pm.gravity = Vector3(0, -5, 0)
	pm.damping_min = 2.0
	pm.damping_max = 4.0
	pm.scale_min = 0.07
	pm.scale_max = 0.17
	pm.scale_curve = _late_shrink
	pm.color = color.lightened(0.45)
	pm.color_ramp = _fade_ramp
	_emit(parent, pos, pm, _quad, _soft_mat, amount, 0.9)

## Backwards-compatible small burst.
static func spawn(parent: Node, pos: Vector3, color: Color) -> void:
	burst(parent, pos, color, 0.6)

## Full bubble pop: flash, streak sparks, glitter, tumbling glass shards, mist.
static func burst(parent: Node, pos: Vector3, color: Color, power: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	_init_shared()
	if not _budget_ok():
		return
	_flash_sprite(parent, pos, color, 1.7 * power, 0.2)
	_sparks(parent, pos, color, int(10 * power), 4.0 * power, 9.0 * power)
	_glitter(parent, pos, color, int(8 * power), power)

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 2.5 * power
	pm.initial_velocity_max = 5.5 * power
	pm.gravity = Vector3(0, -16, 0)
	pm.particle_flag_rotate_y = true
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -600.0
	pm.angular_velocity_max = 600.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.scale_curve = _late_shrink
	pm.color = color
	_emit(parent, pos, pm, _shard_mesh, _shard_mat, int(6 * power), 0.85)

	var mist := ParticleProcessMaterial.new()
	mist.direction = Vector3.UP
	mist.spread = 180.0
	mist.initial_velocity_min = 0.3
	mist.initial_velocity_max = 1.2
	mist.gravity = Vector3.ZERO
	mist.scale_min = 0.7 * power
	mist.scale_max = 1.1 * power
	mist.scale_curve = _grow_curve
	mist.color = color
	mist.color_ramp = _fade_ramp
	_emit(parent, pos, mist, _quad, _mist_mat, 2, 0.5)

## Small spark hit used for wall bounces.
static func spark_burst(parent: Node, pos: Vector3, color: Color, power: float = 0.6) -> void:
	_init_shared()
	if not _budget_ok():
		return
	_flash_sprite(parent, pos, color, 1.6 * power, 0.15)
	_sparks(parent, pos, color, int(14 * power), 3.0, 8.0)

## Cannon muzzle flash.
static func muzzle_flash(parent: Node, pos: Vector3, color: Color, dir: Vector3) -> void:
	_init_shared()
	_flash_sprite(parent, pos, color, 1.8, 0.18)
	_sparks(parent, pos, color, 12, 4.0, 9.0, dir, 28.0)

static func flash_light(parent: Node, pos: Vector3, color: Color, energy: float = 5.0,
		dur: float = 0.35, light_range: float = 6.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	l.position = pos
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)

static func shockwave(parent: Node, pos: Vector3, color: Color, size: float = 3.5, dur: float = 0.5) -> void:
	_init_shared()
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = _shock_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0, 0.55)
	mi.scale = Vector3.ONE * size
	mi.set_instance_shader_parameter("tint", color)
	mi.set_instance_shader_parameter("progress", 0.0)
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float): mi.set_instance_shader_parameter("progress", v), 0.0, 1.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(mi.queue_free)

## Continuous glowing trail; parent it to a moving node.
static func make_trail(color: Color) -> GPUParticles3D:
	_init_shared()
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.4
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-20, -20, -5), Vector3(40, 40, 10))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.08
	pm.scale_max = 0.2
	pm.scale_curve = _shrink_curve
	pm.color = color
	pm.color_ramp = _fade_ramp
	p.process_material = pm
	p.draw_pass_1 = _quad
	p.material_override = _trail_mat
	p.emitting = true
	return p

static func spawn_confetti(parent: Node, pos: Vector3) -> void:
	_init_shared()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 55.0
	pm.initial_velocity_min = 7.0
	pm.initial_velocity_max = 13.0
	pm.gravity = Vector3(0, -7.5, 0)
	pm.damping_min = 1.5
	pm.damping_max = 3.0
	pm.particle_flag_rotate_y = true
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -720.0
	pm.angular_velocity_max = 720.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	pm.scale_curve = _late_shrink
	pm.color_initial_ramp = _rainbow
	var p := _emit(parent, pos, pm, _confetti_mesh, _confetti_mat, 70, 2.4)
	p.visibility_aabb = AABB(Vector3(-15, -15, -8), Vector3(30, 30, 16))
	_flash_sprite(parent, pos, Color(1.0, 0.9, 0.6), 3.0, 0.3)
	_glitter(parent, pos, Color(1.0, 0.85, 0.4), 24, 1.6)
