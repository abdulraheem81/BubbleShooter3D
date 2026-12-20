extends Node3D

const COLS := 9
const BUBBLE_RADIUS := 0.46
const COL_SPACING := 1.0
const ROW_SPACING := 0.87
const WALL_X := 4.72
const TOP_Y := 5.8
const LAUNCHER_POS := Vector3(0.0, -5.8, 0.0)
const NEXT_POS := Vector3(-3.4, -5.9, 0.0)
const DANGER_Y := -4.5
const SHOOT_SPEED := 22.0
const BASE_FOV := 48.0
const DESIGN_ASPECT := 720.0 / 1080.0
const AIM_DOT_COUNT := 44
const AIM_DOT_SPACING := 0.42

const SH_SKY := preload("res://shaders/studio_sky.gdshader")
const SH_NEBULA := preload("res://shaders/nebula_bg.gdshader")
const SH_BACKPLATE := preload("res://shaders/backplate.gdshader")
const SH_NEON := preload("res://shaders/neon.gdshader")
const SH_DANGER := preload("res://shaders/danger_line.gdshader")
const SH_GHOST := preload("res://shaders/ghost_bubble.gdshader")
const SH_POSTFX := preload("res://shaders/postfx.gdshader")
const SH_SPRITE := preload("res://shaders/fx_sprite.gdshader")

const C_CYAN := Color(0.3, 0.8, 1.0)
const C_GOLD := Color(1.0, 0.82, 0.3)
const C_PANEL := Color(0.035, 0.06, 0.14, 0.82)

@onready var board_root: Node3D = $BoardRoot
@onready var ui_layer: CanvasLayer = $UI
@onready var camera: Camera3D = $Camera3D
@onready var key_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment

var grid: Array = [] # Array of Array[Bubble3D or null]
var ceiling_offset: int = 0
var active_colors: int = 3
var shots_before_drop: int = 8
var shots_taken: int = 0
var score: int = 0
var combo_count: int = 0
var game_over: bool = false
var stage_cleared: bool = false
var _initial_bubbles: int = 0

var current_bubble: Bubble3D = null
var next_color: int = 0
var flying_bubble: Bubble3D = null
var fly_vel: Vector3 = Vector3.ZERO
var aim_angle: float = PI * 0.5

# --- 3D visuals
var _chrome_mat: StandardMaterial3D
var _neon_flat: ShaderMaterial
var _neon_flow: ShaderMaterial
var _launcher_pivot: Node3D
var _launcher_rings: Array[Node3D] = []
var _launcher_neon: Array[GeometryInstance3D] = []
var _launcher_tip: MeshInstance3D
var _launcher_light: OmniLight3D
var _launcher_color: Color = C_CYAN
var _launcher_target_color: Color = C_CYAN
var _next_ring: MeshInstance3D
var _aim_dots: Array[MeshInstance3D] = []
var _ghost: MeshInstance3D
var _traj_points: PackedVector3Array = PackedVector3Array()
var _traj_snap: Vector2i = Vector2i(-1, -1)
var _traj_key: String = ""
var _grid_version: int = 0
var _next_preview: Bubble3D = null
var _rail_left: MeshInstance3D
var _rail_right: MeshInstance3D
var _ceiling_bar: Node3D
var _ceiling_neon: MeshInstance3D
var _backplate_mat: ShaderMaterial
var _danger_mat: ShaderMaterial
var _nebula_mat: ShaderMaterial
var _postfx_mat: ShaderMaterial
var _danger: float = 0.0
var _shake_time: float = 0.0
var _shake_dur: float = 0.1
var _shake_strength: float = 0.0
var _cam_base_pos: Vector3 = Vector3(0, 0, 16.5)
var _cam_sway: Vector3 = Vector3.ZERO
var _fov_punch: float = 0.0
var _base_fov: float = BASE_FOV
var _screen_flash: float = 0.0
var _display_score: float = 0.0
var _time: float = 0.0
var _plate_pulse: float = 0.0
var _mascot: Mascot
var _continue_used: bool = false
var _clears_since_ad: int = 0
var _btn_continue: Button
var _consent_root: Control
# Background motion: spring-loaded offset shoved by hits, plus a slow drift
var _bg_offset: Vector2 = Vector2.ZERO
var _bg_vel: Vector2 = Vector2.ZERO
var _cam_kick: Vector3 = Vector3.ZERO
var _cam_kick_vel: Vector3 = Vector3.ZERO
var _ripple_age: float = 10.0
const BG_PLANE_Z := -9.0

# --- UI
var _font: SystemFont
var _ui_root: Control
var _lbl_stage: Label
var _lbl_stage_name: Label
var _lbl_score: Label
var _drop_pips: HBoxContainer
var _btn_mute: Button
var _hint: Label
var _overlay_root: Control
var _overlay_card: PanelContainer
var _overlay_title: Label
var _overlay_sub: Label
var _overlay_best: Label
var _overlay_stars: Array[Label] = []
var _btn_next: Button
var _btn_retry: Button
var _stage_select_root: Control
var _stage_grid: GridContainer
var _combo_label: Label
var _banner: Control
var _banner_title: Label
var _banner_sub: Label

func _ready() -> void:
	_setup_environment()
	_setup_lights()
	_build_background_3d()
	_build_board_frame()
	_build_launcher()
	_build_mascot()
	_build_aim()
	_build_postfx()
	_build_ui()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	load_stage(GameState.current_stage)
	_prewarm_fx()
	if Ads.needs_consent():
		_show_consent_prompt()

## Spawn every effect once, hidden behind the back plate, so shader
## pipelines compile during the stage intro instead of on the first pop.
func _prewarm_fx() -> void:
	var hidden := Vector3(0, 0, -3.5)
	PopEffect.burst(board_root, hidden, Color.WHITE, 0.3)
	PopEffect.spark_burst(board_root, hidden, Color.WHITE, 0.3)
	PopEffect.shockwave(board_root, hidden + Vector3(0, 0, -0.6), Color.WHITE, 1.0, 0.2)
	var warm := Node3D.new()
	warm.position = hidden
	board_root.add_child(warm)
	var ribbon := TrailRibbon.new()
	warm.add_child(ribbon)
	warm.add_child(PopEffect.make_trail(Color.WHITE))
	get_tree().create_timer(0.5).timeout.connect(warm.queue_free)

# =====================================================================
#  ENVIRONMENT & LIGHTING
# =====================================================================
func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.01, 0.025)
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SH_SKY
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.62)
	env.ambient_light_energy = 0.45

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	env.glow_enabled = true
	env.glow_normalized = false
	for i in range(7):
		env.set_glow_level(i, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 0.85)
	env.set_glow_level(3, 0.65)
	env.set_glow_level(4, 0.3)
	env.set_glow_level(5, 0.15)
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.9
	env.glow_hdr_scale = 2.0

	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	world_env.environment = env

func _setup_lights() -> void:
	key_light.rotation_degrees = Vector3(-40, -28, 0)
	key_light.light_color = Color(1.0, 0.95, 0.88)
	key_light.light_energy = 1.15
	key_light.light_specular = 1.2
	key_light.shadow_enabled = true
	key_light.light_angular_distance = 2.5
	key_light.shadow_blur = 1.5
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key_light.directional_shadow_max_distance = 40.0

	_add_omni(Vector3(-6.5, 1.5, 1.8), Color(0.2, 0.7, 1.0), 3.2, 12.0)   # cyan rim
	_add_omni(Vector3(6.5, -1.0, 1.8), Color(1.0, 0.25, 0.75), 2.8, 12.0)  # magenta rim
	_add_omni(Vector3(0, 9.0, 5.0), Color(0.6, 0.5, 1.0), 1.4, 14.0)       # violet top fill

func _add_omni(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.2
	add_child(l)
	return l

func _fit_camera() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs.y <= 0.0:
		return
	var aspect := vs.x / vs.y
	if aspect < DESIGN_ASPECT:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		_base_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(BASE_FOV * 0.5)) * DESIGN_ASPECT))
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_base_fov = BASE_FOV
	camera.fov = _base_fov

# =====================================================================
#  3D WORLD
# =====================================================================
func _build_background_3d() -> void:
	var neb := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(64, 46)
	neb.mesh = q
	neb.position = Vector3(0, 0, -9.0)
	neb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nebula_mat = ShaderMaterial.new()
	_nebula_mat.shader = SH_NEBULA
	neb.material_override = _nebula_mat
	add_child(neb)

	# Drifting out-of-focus bokeh orbs
	var bokeh := GPUParticles3D.new()
	bokeh.amount = 26
	bokeh.lifetime = 16.0
	bokeh.preprocess = 16.0
	bokeh.position = Vector3(0, -11.0, -5.5)
	bokeh.visibility_aabb = AABB(Vector3(-16, -2, -4), Vector3(32, 28, 8))
	bokeh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11, 1, 2.5)
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.scale_max = 1.9
	pm.color_ramp = PopEffect.make_gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.15, 0.8, 1.0])
	pm.color_initial_ramp = PopEffect.make_gradient([Color(0.2, 0.6, 1.0), Color(0.6, 0.3, 1.0), Color(1.0, 0.3, 0.7), Color(0.2, 0.9, 0.9)], [0.0, 0.35, 0.7, 1.0])
	bokeh.process_material = pm
	var bq := QuadMesh.new()
	bq.size = Vector2(1, 1)
	bokeh.draw_pass_1 = bq
	var bm := ShaderMaterial.new()
	bm.shader = SH_SPRITE
	bm.set_shader_parameter("intensity", 0.35)
	bm.set_shader_parameter("softness", 1.3)
	bm.set_shader_parameter("core_amount", 0.0)
	bokeh.material_override = bm
	add_child(bokeh)

	# Fine sparkling dust in front of the board
	var dust := GPUParticles3D.new()
	dust.amount = 40
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.position = Vector3(0, 0, 1.5)
	dust.visibility_aabb = AABB(Vector3(-10, -10, -3), Vector3(20, 20, 6))
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dm := ParticleProcessMaterial.new()
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = Vector3(6, 8, 1.5)
	dm.direction = Vector3.UP
	dm.spread = 180.0
	dm.initial_velocity_min = 0.05
	dm.initial_velocity_max = 0.25
	dm.gravity = Vector3.ZERO
	dm.turbulence_enabled = true
	dm.turbulence_noise_strength = 0.6
	dm.scale_min = 0.04
	dm.scale_max = 0.1
	dm.color = Color(0.7, 0.9, 1.0)
	dm.color_ramp = PopEffect.make_gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
	dust.process_material = dm
	dust.draw_pass_1 = bq
	var dmat := ShaderMaterial.new()
	dmat.shader = SH_SPRITE
	dmat.set_shader_parameter("intensity", 1.6)
	dmat.set_shader_parameter("softness", 2.0)
	dmat.set_shader_parameter("core_amount", 0.6)
	dust.material_override = dmat
	add_child(dust)

func _make_neon_mat(flow: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_NEON
	m.set_shader_parameter("flow", flow)
	return m

func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(radius: float, height: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segs
	c.rings = 1
	return c

func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 48
	t.ring_segments = 12
	return t

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _build_board_frame() -> void:
	_chrome_mat = StandardMaterial3D.new()
	_chrome_mat.albedo_color = Color(0.1, 0.11, 0.16)
	_chrome_mat.metallic = 1.0
	_chrome_mat.roughness = 0.2
	_chrome_mat.clearcoat_enabled = true
	_chrome_mat.clearcoat = 0.6
	_chrome_mat.clearcoat_roughness = 0.1
	_neon_flat = _make_neon_mat(false)
	_neon_flow = _make_neon_mat(true)

	# Playfield back plate
	var pq := QuadMesh.new()
	pq.size = Vector2(9.5, 28.0)
	_backplate_mat = ShaderMaterial.new()
	_backplate_mat.shader = SH_BACKPLATE
	_backplate_mat.set_shader_parameter("danger_y", DANGER_Y - BUBBLE_RADIUS)
	_mesh(pq, _backplate_mat, Vector3(0, 0.0, -0.75), board_root)

	# Side rails: chrome housing + flowing neon tube
	for side in [-1.0, 1.0]:
		_mesh(_box(Vector3(0.36, 28.0, 1.0)), _chrome_mat, Vector3(side * 4.97, 0.0, -0.3), board_root)
		var tube := _mesh(_cyl(0.055, 28.0), _neon_flow, Vector3(side * 4.80, 0.0, 0.22), board_root, false)
		tube.set_instance_shader_parameter("neon_color", Color(0.25, 0.7, 1.0))
		tube.set_instance_shader_parameter("neon_energy", 1.8)
		if side < 0.0:
			_rail_left = tube
		else:
			_rail_right = tube

	# Ceiling bar (moves down with the ceiling)
	_ceiling_bar = Node3D.new()
	board_root.add_child(_ceiling_bar)
	_mesh(_box(Vector3(10.3, 0.4, 1.0)), _chrome_mat, Vector3(0, 0.2, -0.3), _ceiling_bar)
	_ceiling_neon = _mesh(_cyl(0.055, 9.6), _neon_flow, Vector3(0, -0.02, 0.22), _ceiling_bar, false)
	_ceiling_neon.rotation_degrees.z = 90.0
	_ceiling_neon.set_instance_shader_parameter("neon_color", Color(0.55, 0.45, 1.0))
	_ceiling_bar.position.y = _ceiling_y()

	# Bottom deck
	# Deck extends far down so tall phone screens are filled; its top edge stays at y = -7.1
	_mesh(_box(Vector3(10.3, 6.0, 1.2)), _chrome_mat, Vector3(0, -10.1, -0.3), board_root)
	var deck_neon := _mesh(_cyl(0.045, 9.6), _neon_flat, Vector3(0, -7.08, 0.3), board_root, false)
	deck_neon.rotation_degrees.z = 90.0
	deck_neon.set_instance_shader_parameter("neon_color", Color(0.25, 0.7, 1.0))
	deck_neon.set_instance_shader_parameter("neon_energy", 1.6)

	# Danger laser
	var dq := QuadMesh.new()
	dq.size = Vector2(9.44, 0.6)
	_danger_mat = ShaderMaterial.new()
	_danger_mat.shader = SH_DANGER
	_mesh(dq, _danger_mat, Vector3(0, DANGER_Y - BUBBLE_RADIUS, -0.55), board_root, false)

func _ceiling_y() -> float:
	return TOP_Y - ceiling_offset * ROW_SPACING + BUBBLE_RADIUS + 0.12

func _build_launcher() -> void:
	var base := Node3D.new()
	base.position = LAUNCHER_POS
	board_root.add_child(base)

	var ped := CylinderMesh.new()
	ped.top_radius = 0.85
	ped.bottom_radius = 1.15
	ped.height = 0.7
	ped.radial_segments = 6
	ped.rings = 1
	_mesh(ped, _chrome_mat, Vector3(0, -0.85, -0.35), base)

	var collar := _mesh(_torus(0.58, 0.74), _chrome_mat, Vector3(0, 0, -0.1), base)
	collar.rotation_degrees.x = 90.0
	var cneon := _mesh(_torus(0.545, 0.585), _neon_flat, Vector3(0, 0, -0.05), base, false)
	cneon.rotation_degrees.x = 90.0
	_launcher_neon.append(cneon)

	for i in range(2):
		var inner := 0.68 + i * 0.09
		var g := _mesh(_torus(inner, inner + 0.022), _neon_flat, Vector3.ZERO, base, false)
		g.set_instance_shader_parameter("neon_energy", 2.2)
		_launcher_rings.append(g)
		_launcher_neon.append(g)

	_launcher_pivot = Node3D.new()
	_launcher_pivot.position = LAUNCHER_POS
	board_root.add_child(_launcher_pivot)

	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.17
	barrel.bottom_radius = 0.27
	barrel.height = 1.25
	barrel.radial_segments = 20
	_mesh(barrel, _chrome_mat, Vector3(0, 0.95, -0.42), _launcher_pivot)
	var band1 := _mesh(_torus(0.19, 0.235), _neon_flat, Vector3(0, 1.38, -0.42), _launcher_pivot, false)
	var band2 := _mesh(_torus(0.235, 0.28), _neon_flat, Vector3(0, 0.78, -0.42), _launcher_pivot, false)
	_launcher_neon.append(band1)
	_launcher_neon.append(band2)
	for side in [-1.0, 1.0]:
		var fin := _mesh(_box(Vector3(0.07, 0.75, 0.32)), _chrome_mat, Vector3(side * 0.33, 0.62, -0.42), _launcher_pivot)
		fin.rotation_degrees.z = side * 12.0

	var tip_mat := ShaderMaterial.new()
	tip_mat.shader = SH_SPRITE
	tip_mat.set_shader_parameter("intensity", 1.6)
	tip_mat.set_shader_parameter("softness", 2.0)
	var tq := QuadMesh.new()
	tq.size = Vector2(0.7, 0.7)
	_launcher_tip = _mesh(tq, tip_mat, Vector3(0, 1.62, -0.3), _launcher_pivot, false)

	_launcher_light = OmniLight3D.new()
	_launcher_light.position = LAUNCHER_POS + Vector3(0, 0.6, 1.3)
	_launcher_light.omni_range = 4.5
	_launcher_light.light_energy = 2.2
	board_root.add_child(_launcher_light)

	# "Next" pedestal
	var nped := CylinderMesh.new()
	nped.top_radius = 0.5
	nped.bottom_radius = 0.68
	nped.height = 0.4
	nped.radial_segments = 6
	nped.rings = 1
	_mesh(nped, _chrome_mat, NEXT_POS + Vector3(0, -0.55, -0.3), board_root)
	_next_ring = _mesh(_torus(0.42, 0.45), _neon_flat, NEXT_POS + Vector3(0, 0, -0.05), board_root, false)
	_next_ring.rotation_degrees.x = 90.0
	_next_ring.set_instance_shader_parameter("neon_energy", 1.8)

	var swap_lbl := Label3D.new()
	swap_lbl.text = "NEXT"
	swap_lbl.font = _get_font()
	swap_lbl.font_size = 30
	swap_lbl.outline_size = 8
	swap_lbl.outline_modulate = Color(0, 0, 0, 0.8)
	swap_lbl.modulate = Color(0.7, 0.9, 1.0)
	swap_lbl.position = NEXT_POS + Vector3(0, -0.72, 0.5)
	board_root.add_child(swap_lbl)

func _build_mascot() -> void:
	_mascot = Mascot.new()
	_mascot.font = _get_font()
	_mascot.position = Vector3(3.4, -6.82, 0.15)
	board_root.add_child(_mascot)

func _build_aim() -> void:
	var dot_mat := ShaderMaterial.new()
	dot_mat.shader = SH_SPRITE
	dot_mat.set_shader_parameter("intensity", 2.0)
	dot_mat.set_shader_parameter("softness", 1.5)
	dot_mat.set_shader_parameter("core_amount", 0.8)
	var dq := QuadMesh.new()
	dq.size = Vector2(0.26, 0.26)
	for i in range(AIM_DOT_COUNT):
		var dot := _mesh(dq, dot_mat, Vector3.ZERO, board_root, false)
		dot.visible = false
		_aim_dots.append(dot)

	var gs := SphereMesh.new()
	gs.radius = BUBBLE_RADIUS
	gs.height = BUBBLE_RADIUS * 2.0
	var gm := ShaderMaterial.new()
	gm.shader = SH_GHOST
	_ghost = _mesh(gs, gm, Vector3.ZERO, board_root, false)
	_ghost.visible = false

func _build_postfx() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_postfx_mat = ShaderMaterial.new()
	_postfx_mat.shader = SH_POSTFX
	rect.material = _postfx_mat
	layer.add_child(rect)

# =====================================================================
#  UI
# =====================================================================
func _get_font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Avenir Next", "Futura", "Segoe UI", "Roboto", "Helvetica Neue", "Arial"])
		_font.font_weight = 700
	return _font

func _style(bg: Color, border: Color, radius: int = 16, border_w: int = 2, glow: Color = Color(0, 0, 0, 0), glow_size: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = glow
	sb.shadow_size = glow_size
	sb.anti_aliasing = true
	return sb

func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _get_font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", Color(0.9, 0.95, 1.0))
	t.set_color("font_outline_color", "Label", Color(0.01, 0.02, 0.06, 0.9))
	t.set_constant("outline_size", "Label", 6)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_constant("shadow_offset_x", "Label", 0)

	var normal := _style(Color(0.08, 0.14, 0.3, 0.92), Color(0.35, 0.75, 1.0, 0.85), 14, 2, Color(0.2, 0.6, 1.0, 0.25), 6)
	var hover := _style(Color(0.12, 0.22, 0.44, 0.95), Color(0.55, 0.88, 1.0, 1.0), 14, 2, Color(0.3, 0.75, 1.0, 0.5), 12)
	var pressed := _style(Color(0.05, 0.1, 0.22, 0.95), Color(0.6, 0.9, 1.0, 1.0), 14, 2, Color(0.3, 0.75, 1.0, 0.3), 4)
	var disabled := _style(Color(0.06, 0.07, 0.12, 0.6), Color(0.25, 0.28, 0.4, 0.5), 14, 2)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.92, 0.97, 1.0))
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", Color(0.75, 0.92, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.65, 0.7))
	t.set_constant("outline_size", "Button", 4)
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.6))
	return t

func _label(text: String, size: int, color: Color = Color(0.9, 0.95, 1.0), align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, size: Vector2, font_size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_entered.connect(func(): _hover_pop(b))
	return b

func _hover_pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * 1.06, 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.12)

func _full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

func _build_ui() -> void:
	ui_layer.layer = 2
	_ui_root = Control.new()
	_full_rect(_ui_root)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = _build_theme()
	ui_layer.add_child(_ui_root)

	# ---------- HUD
	var hud := PanelContainer.new()
	hud.add_theme_stylebox_override("panel", _style(C_PANEL, Color(0.3, 0.7, 1.0, 0.55), 20, 2, Color(0.15, 0.5, 1.0, 0.22), 16))
	hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.offset_left = 12
	hud.offset_right = -12
	hud.offset_top = 10
	hud.offset_bottom = 84
	_ui_root.add_child(hud)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	hud.add_child(row)

	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", -4)
	row.add_child(sv)
	_lbl_stage = _label("STAGE 1 / 30", 13, Color(0.45, 0.8, 1.0))
	sv.add_child(_lbl_stage)
	_lbl_stage_name = _label("", 22)
	_lbl_stage_name.clip_text = true
	_lbl_stage_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sv.add_child(_lbl_stage_name)

	var scv := VBoxContainer.new()
	scv.alignment = BoxContainer.ALIGNMENT_CENTER
	scv.custom_minimum_size = Vector2(118, 0)
	scv.add_theme_constant_override("separation", -6)
	row.add_child(scv)
	scv.add_child(_label("SCORE", 12, Color(1.0, 0.8, 0.4, 0.75), HORIZONTAL_ALIGNMENT_CENTER))
	_lbl_score = _label("0", 32, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	scv.add_child(_lbl_score)

	var dv := VBoxContainer.new()
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 4)
	row.add_child(dv)
	dv.add_child(_label("CEILING DROP", 11, Color(0.6, 0.85, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER))
	_drop_pips = HBoxContainer.new()
	_drop_pips.alignment = BoxContainer.ALIGNMENT_CENTER
	_drop_pips.add_theme_constant_override("separation", 4)
	dv.add_child(_drop_pips)

	var btn_stages := _button("≡", Vector2(46, 46), 24)
	btn_stages.tooltip_text = "Stages"
	btn_stages.pressed.connect(_show_stage_select)
	row.add_child(btn_stages)
	var btn_restart := _button("↻", Vector2(46, 46), 24)
	btn_restart.tooltip_text = "Restart"
	btn_restart.pressed.connect(func(): load_stage(GameState.current_stage))
	row.add_child(btn_restart)
	_btn_mute = _button("♪", Vector2(46, 46), 24)
	_btn_mute.tooltip_text = "Sound"
	_btn_mute.modulate.a = 0.45 if GameState.muted else 1.0
	_btn_mute.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_btn_mute.modulate.a = 0.45 if m else 1.0
	)
	row.add_child(_btn_mute)

	# ---------- Bottom hint
	_hint = _label("Aim with mouse / touch  •  Click to shoot  •  Right-click / Space to swap", 14, Color(0.75, 0.85, 1.0, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -34
	_hint.offset_bottom = -8
	_ui_root.add_child(_hint)

	# ---------- Combo text
	_combo_label = _label("", 64, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_combo_label.add_theme_constant_override("outline_size", 14)
	_combo_label.set_anchors_preset(Control.PRESET_CENTER)
	_combo_label.offset_left = -320
	_combo_label.offset_right = 320
	_combo_label.offset_top = -170
	_combo_label.offset_bottom = -80
	_combo_label.visible = false
	_ui_root.add_child(_combo_label)

	# ---------- Stage banner
	_banner = VBoxContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -320
	_banner.offset_right = 320
	_banner.offset_top = -60
	_banner.offset_bottom = 60
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_ui_root.add_child(_banner)
	_banner_title = _label("", 58, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_title.add_theme_constant_override("outline_size", 14)
	_banner.add_child(_banner_title)
	_banner_sub = _label("", 24, Color(0.55, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_child(_banner_sub)

	# ---------- Win / Lose overlay
	_overlay_root = Control.new()
	_full_rect(_overlay_root)
	_overlay_root.visible = false
	_ui_root.add_child(_overlay_root)
	var dim := ColorRect.new()
	_full_rect(dim)
	dim.color = Color(0.0, 0.01, 0.04, 0.55)
	_overlay_root.add_child(dim)
	var center := CenterContainer.new()
	_full_rect(center)
	_overlay_root.add_child(center)
	_overlay_card = PanelContainer.new()
	_overlay_card.custom_minimum_size = Vector2(480, 0)
	var card_style := _style(Color(0.04, 0.07, 0.16, 0.94), Color(0.35, 0.8, 1.0, 0.9), 26, 3, Color(0.2, 0.6, 1.0, 0.35), 28)
	card_style.set_content_margin_all(30)
	_overlay_card.add_theme_stylebox_override("panel", card_style)
	center.add_child(_overlay_card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	_overlay_card.add_child(vbox)
	_overlay_title = _label("", 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_overlay_title.add_theme_constant_override("outline_size", 10)
	vbox.add_child(_overlay_title)
	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 14)
	vbox.add_child(stars_row)
	for i in range(3):
		var st := _label("★", 58, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		st.custom_minimum_size = Vector2(64, 64)
		st.add_theme_constant_override("outline_size", 10)
		stars_row.add_child(st)
		_overlay_stars.append(st)
	_overlay_sub = _label("", 22, Color(0.85, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_overlay_sub)
	_overlay_best = _label("", 15, Color(1.0, 0.8, 0.4, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_overlay_best)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)
	_btn_continue = _button("▶  WATCH AD TO CONTINUE", Vector2(0, 58), 21)
	_btn_continue.add_theme_stylebox_override("normal", _style(Color(0.42, 0.3, 0.06, 0.95), Color(1.0, 0.82, 0.3, 0.95), 14, 2, Color(1.0, 0.8, 0.3, 0.35), 10))
	_btn_continue.add_theme_stylebox_override("hover", _style(Color(0.55, 0.4, 0.08, 0.98), Color(1.0, 0.9, 0.5, 1.0), 14, 2, Color(1.0, 0.8, 0.3, 0.55), 16))
	_btn_continue.visible = false
	_btn_continue.pressed.connect(_on_continue_pressed)
	vbox.add_child(_btn_continue)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 14)
	vbox.add_child(hbox)
	_btn_next = _button("NEXT  ▶", Vector2(140, 52), 20)
	_btn_next.add_theme_stylebox_override("normal", _style(Color(0.1, 0.42, 0.3, 0.95), Color(0.35, 1.0, 0.6, 0.9), 14, 2, Color(0.2, 1.0, 0.5, 0.3), 8))
	_btn_next.add_theme_stylebox_override("hover", _style(Color(0.14, 0.55, 0.38, 0.98), Color(0.5, 1.0, 0.7, 1.0), 14, 2, Color(0.2, 1.0, 0.5, 0.5), 14))
	_btn_next.pressed.connect(_on_next_pressed)
	hbox.add_child(_btn_next)
	_btn_retry = _button("RETRY", Vector2(120, 52), 20)
	_btn_retry.pressed.connect(func(): load_stage(GameState.current_stage))
	hbox.add_child(_btn_retry)
	var btn_menu := _button("STAGES", Vector2(120, 52), 20)
	btn_menu.pressed.connect(_show_stage_select)
	hbox.add_child(btn_menu)

	# ---------- Stage select
	_stage_select_root = Control.new()
	_full_rect(_stage_select_root)
	_stage_select_root.visible = false
	_ui_root.add_child(_stage_select_root)
	var dim2 := ColorRect.new()
	_full_rect(dim2)
	dim2.color = Color(0.0, 0.01, 0.04, 0.65)
	_stage_select_root.add_child(dim2)
	var center2 := CenterContainer.new()
	_full_rect(center2)
	_stage_select_root.add_child(center2)
	var sel_panel := PanelContainer.new()
	var sel_style := _style(Color(0.035, 0.06, 0.15, 0.96), Color(0.45, 0.65, 1.0, 0.9), 26, 3, Color(0.3, 0.4, 1.0, 0.35), 28)
	sel_style.set_content_margin_all(26)
	sel_panel.add_theme_stylebox_override("panel", sel_style)
	center2.add_child(sel_panel)
	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 12)
	sel_panel.add_child(svbox)
	var stitle := _label("SELECT STAGE", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	stitle.add_theme_constant_override("outline_size", 10)
	svbox.add_child(stitle)
	svbox.add_child(_label("Clear a stage to unlock the next one", 14, Color(0.6, 0.8, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER))
	_stage_grid = GridContainer.new()
	_stage_grid.columns = 5
	_stage_grid.add_theme_constant_override("h_separation", 10)
	_stage_grid.add_theme_constant_override("v_separation", 10)
	svbox.add_child(_stage_grid)
	var btn_close := _button("CLOSE", Vector2(0, 50), 20)
	btn_close.pressed.connect(func(): _stage_select_root.visible = false)
	svbox.add_child(btn_close)

func _rebuild_pips() -> void:
	for c in _drop_pips.get_children():
		c.queue_free()
	for i in range(shots_before_drop):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(9, 20)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.4, 0.85, 1.0)
		sb.set_corner_radius_all(3)
		sb.shadow_color = Color(0.3, 0.8, 1.0, 0.5)
		sb.shadow_size = 4
		pip.add_theme_stylebox_override("panel", sb)
		_drop_pips.add_child(pip)

func _show_stage_select() -> void:
	for c in _stage_grid.get_children():
		c.queue_free()
	for s in range(1, GameState.TOTAL_STAGES + 1):
		var unlocked := s <= GameState.unlocked_stage
		var cleared := GameState.high_scores.has(s)
		var b := _button(str(s), Vector2(96, 66), 24)
		if cleared:
			b.text = "%d\n★ %d" % [s, int(GameState.high_scores[s])]
			b.add_theme_font_size_override("font_size", 17)
			_apply_button_style(b, Color(0.08, 0.36, 0.27), Color(0.3, 0.95, 0.6))
		elif not unlocked:
			b.text = "🔒"
			b.disabled = true
		if s == GameState.current_stage and unlocked:
			_apply_button_style(b, Color(0.2, 0.2, 0.5), Color(1.0, 0.82, 0.3))
		var stage_idx := s
		b.pressed.connect(func():
			_stage_select_root.visible = false
			load_stage(stage_idx)
		)
		_stage_grid.add_child(b)
	_pop_in(_stage_select_root)

func _apply_button_style(btn: Button, bg: Color, border: Color) -> void:
	btn.add_theme_stylebox_override("normal", _style(bg, border, 14, 2, Color(border.r, border.g, border.b, 0.25), 6))
	btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.15), border.lightened(0.2), 14, 2, Color(border.r, border.g, border.b, 0.5), 12))
	btn.add_theme_stylebox_override("pressed", _style(bg.darkened(0.2), border, 14, 2))

func _pop_in(root: Control) -> void:
	root.visible = true
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.2)

# =====================================================================
#  STAGE FLOW
# =====================================================================
func load_stage(stage_num: int) -> void:
	GameState.current_stage = stage_num
	_overlay_root.visible = false
	_stage_select_root.visible = false
	game_over = false
	stage_cleared = false
	ceiling_offset = 0
	shots_taken = 0
	score = 0
	_display_score = 0.0
	combo_count = 0
	_danger = 0.0
	_continue_used = false
	if _mascot:
		_mascot.reset()

	for row in grid:
		for b in row:
			if is_instance_valid(b):
				b.queue_free()
	grid.clear()
	if is_instance_valid(current_bubble):
		current_bubble.queue_free()
	if is_instance_valid(_next_preview):
		_next_preview.queue_free()
	if is_instance_valid(flying_bubble):
		flying_bubble.queue_free()
	flying_bubble = null

	var data := StageData.get_stage(stage_num)
	active_colors = data["colors"]
	shots_before_drop = data["shots_before_drop"]
	var raw_grid: Array = data["grid"]

	_initial_bubbles = 0
	for r in range(raw_grid.size()):
		var row_nodes: Array = []
		var raw_row: Array = raw_grid[r]
		for c in range(raw_row.size()):
			var col_idx: int = raw_row[c]
			if col_idx >= 0:
				var b := _spawn_bubble(col_idx, grid_to_world(r, c))
				b.grid_row = r
				b.grid_col = c
				b.appear(0.15 + r * 0.06 + absf(c - 4.0) * 0.02)
				row_nodes.append(b)
				_initial_bubbles += 1
			else:
				row_nodes.append(null)
		grid.append(row_nodes)
	_grid_version += 1

	_ceiling_bar.position.y = _ceiling_y()
	_backplate_mat.set_shader_parameter("ceiling_y", _ceiling_y())
	_lbl_stage.text = "STAGE %d / %d" % [stage_num, GameState.TOTAL_STAGES]
	_lbl_stage_name.text = str(data["name"])
	_rebuild_pips()
	next_color = _pick_available_color()
	_spawn_loaded_bubble()
	_update_hud()
	_show_banner("STAGE %d" % stage_num, str(data["name"]))

func _spawn_bubble(col_idx: int, pos: Vector3) -> Bubble3D:
	var b := Bubble3D.new()
	b.color_index = col_idx
	b.position = pos
	board_root.add_child(b)
	return b

func _spawn_loaded_bubble() -> void:
	current_bubble = _spawn_bubble(next_color, LAUNCHER_POS)
	current_bubble.appear(0.0)
	next_color = _pick_available_color()
	if is_instance_valid(_next_preview):
		_next_preview.queue_free()
	_next_preview = _spawn_bubble(next_color, NEXT_POS)
	_next_preview.scale = Vector3.ONE * 0.72
	_launcher_target_color = Bubble3D.get_color_value(current_bubble.color_index)

func _pick_available_color() -> int:
	var present: Array[int] = []
	for row in grid:
		for b in row:
			if is_instance_valid(b) and not present.has(b.color_index):
				present.append(b.color_index)
	if present.is_empty():
		return randi_range(0, active_colors - 1)
	return present[randi_range(0, present.size() - 1)]

func grid_to_world(r: int, c: int) -> Vector3:
	var row_cols := COLS - (r % 2)
	var x_offset := -((row_cols - 1) * COL_SPACING) * 0.5
	var x := x_offset + c * COL_SPACING
	var y := TOP_Y - (r + ceiling_offset) * ROW_SPACING
	return Vector3(x, y, 0.0)

# =====================================================================
#  INPUT
# =====================================================================
func _unhandled_input(event: InputEvent) -> void:
	if game_over or stage_cleared or _stage_select_root.visible or _overlay_root.visible:
		return
	if is_instance_valid(_consent_root):
		return
	if event is InputEventMouseMotion:
		_update_aim(event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_update_aim(event.position)
			_shoot()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_swap_bubble()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_swap_bubble()

func _swap_bubble() -> void:
	if flying_bubble != null or not is_instance_valid(current_bubble):
		return
	var tmp := current_bubble.color_index
	current_bubble.set_color_index(next_color)
	next_color = tmp
	if is_instance_valid(_next_preview):
		_next_preview.set_color_index(next_color)
	_launcher_target_color = Bubble3D.get_color_value(current_bubble.color_index)
	_traj_key = ""
	AudioManager.play_bounce()

func _update_aim(screen_pos: Vector2) -> void:
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	if absf(ray_dir.z) < 0.001:
		return
	var t := -ray_origin.z / ray_dir.z
	var hit := ray_origin + ray_dir * t
	var dir := hit - LAUNCHER_POS
	var angle := atan2(dir.y, dir.x)
	aim_angle = clampf(angle, 0.18, PI - 0.18)
	_launcher_pivot.rotation.z = aim_angle - PI * 0.5

func _shoot() -> void:
	if flying_bubble != null or not is_instance_valid(current_bubble):
		return
	flying_bubble = current_bubble
	current_bubble = null
	var dir := Vector3(cos(aim_angle), sin(aim_angle), 0.0)
	fly_vel = dir * SHOOT_SPEED
	var col := Bubble3D.get_color_value(flying_bubble.color_index)
	AudioManager.play_shoot()
	_attach_flight_fx(flying_bubble, col)
	PopEffect.muzzle_flash(board_root, LAUNCHER_POS + dir * 1.55, col, dir)
	PopEffect.flash_light(board_root, LAUNCHER_POS + dir * 1.5 + Vector3(0, 0, 1.0), col, 4.0, 0.2, 5.0)
	_add_shake(0.07, 0.05)
	_bg_impulse(-Vector2(dir.x, dir.y), 3.0, 0.4)
	var recoil := -dir * 0.22
	var tw := _launcher_pivot.create_tween()
	tw.tween_property(_launcher_pivot, "position", LAUNCHER_POS + recoil, 0.04)
	tw.tween_property(_launcher_pivot, "position", LAUNCHER_POS, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if _hint.modulate.a > 0.0:
		var htw := _hint.create_tween()
		htw.tween_property(_hint, "modulate:a", 0.0, 0.8)

func _attach_flight_fx(b: Bubble3D, col: Color) -> void:
	var light := OmniLight3D.new()
	light.name = "FlightLight"
	light.light_color = col
	light.light_energy = 3.2
	light.omni_range = 4.2
	light.position = Vector3(0, 0, 0.6)
	b.add_child(light)
	var ribbon := TrailRibbon.new()
	ribbon.name = "FlightRibbon"
	ribbon.color = col
	b.add_child(ribbon)
	var trail := PopEffect.make_trail(col)
	trail.name = "FlightTrail"
	b.add_child(trail)

func _detach_flight_fx(b: Bubble3D) -> void:
	var light := b.get_node_or_null("FlightLight") as OmniLight3D
	if light:
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", 0.0, 0.3)
		tw.tween_callback(light.queue_free)
	var ribbon := b.get_node_or_null("FlightRibbon") as TrailRibbon
	if ribbon:
		ribbon.stop()
	var trail := b.get_node_or_null("FlightTrail") as GPUParticles3D
	if trail:
		trail.emitting = false
		get_tree().create_timer(0.6).timeout.connect(trail.queue_free)

# =====================================================================
#  FRAME UPDATE
# =====================================================================
func _process(delta: float) -> void:
	Ads.set_banner_visible(game_over or stage_cleared or _stage_select_root.visible or _overlay_root.visible)
	_time += delta
	_update_background_motion(delta)
	_update_camera(delta)
	_update_launcher_visuals(delta)
	_update_danger(delta)
	_update_aim_visuals()
	_mascot.danger = _danger
	if is_instance_valid(flying_bubble):
		_mascot.look_at_world(flying_bubble.position)
	elif _traj_points.size() > 0:
		_mascot.look_at_world(_traj_points[_traj_points.size() - 1])
	if flying_bubble != null:
		_step_flying_bubble(delta)
	_display_score = lerpf(_display_score, float(score), 1.0 - exp(-delta * 8.0))
	if absf(_display_score - score) < 0.5:
		_display_score = score
	_lbl_score.text = str(int(round(_display_score)))
	_update_pip_pulse()
	_plate_pulse = move_toward(_plate_pulse, 0.0, delta * 2.0)
	_backplate_mat.set_shader_parameter("pulse", _plate_pulse)
	_screen_flash = move_toward(_screen_flash, 0.0, delta * 2.5)
	_postfx_mat.set_shader_parameter("flash", _screen_flash)

func _add_shake(dur: float, strength: float) -> void:
	if strength >= _shake_strength * (_shake_time / maxf(_shake_dur, 0.001)):
		_shake_time = dur
		_shake_dur = dur
		_shake_strength = strength

func _update_camera(delta: float) -> void:
	var target_sway := Vector3(cos(aim_angle) * 0.3, 0.0, 0.0)
	_cam_sway = _cam_sway.lerp(target_sway, 1.0 - exp(-delta * 2.5))
	var shake := Vector3.ZERO
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / _shake_dur, 0.0, 1.0)
		shake = Vector3(sin(_time * 71.0) + sin(_time * 37.0) * 0.5, cos(_time * 57.0) + cos(_time * 23.0) * 0.5, 0.0) * _shake_strength * k
	camera.position = _cam_base_pos + _cam_sway + _cam_kick + shake
	camera.rotation.y = atan(_cam_sway.x / _cam_base_pos.z)
	_fov_punch = move_toward(_fov_punch, 0.0, delta * 10.0)
	camera.fov = _base_fov - _fov_punch

## Push the background (and nudge the camera) in a direction. Springs back.
func _bg_impulse(dir: Vector2, strength: float, cam_strength: float = 0.0) -> void:
	_bg_vel += dir * strength
	_cam_kick_vel += Vector3(dir.x, dir.y, 0.0) * cam_strength

## Send a ripple through space from a world position on the board.
func _bg_ripple(world_pos: Vector3, col: Color, strength: float) -> void:
	var k := (_cam_base_pos.z - BG_PLANE_Z) / _cam_base_pos.z
	var center := Vector2(world_pos.x, world_pos.y) * k
	_ripple_age = 0.0
	for m in [_nebula_mat, _backplate_mat]:
		m.set_shader_parameter("ripple_center", center)
		m.set_shader_parameter("ripple_strength", strength)
		m.set_shader_parameter("ripple_color", col)

func _update_background_motion(delta: float) -> void:
	# Springs: background offset (soft, floaty) and camera kick (tight)
	_bg_vel += (-_bg_offset * 14.0 - _bg_vel * 3.2) * delta
	_bg_offset += _bg_vel * delta
	_cam_kick_vel += (-_cam_kick * 60.0 - _cam_kick_vel * 9.0) * delta
	_cam_kick += _cam_kick_vel * delta
	_ripple_age += delta
	# Camera movement is amplified so the deep layers visibly slide
	var cam_off := camera.position - _cam_base_pos
	var drift := Vector2(sin(_time * 0.11) * 1.5, _time * 0.35)
	var parallax := Vector2(cam_off.x, cam_off.y) * 6.0 + _bg_offset + drift
	for m in [_nebula_mat, _backplate_mat]:
		m.set_shader_parameter("bg_parallax", parallax)
		m.set_shader_parameter("ripple_age", _ripple_age)

func _update_launcher_visuals(delta: float) -> void:
	_launcher_color = _launcher_color.lerp(_launcher_target_color, 1.0 - exp(-delta * 10.0))
	for g in _launcher_neon:
		g.set_instance_shader_parameter("neon_color", _launcher_color)
	_launcher_tip.set_instance_shader_parameter("tint", _launcher_color)
	_launcher_light.light_color = _launcher_color
	_launcher_light.light_energy = 2.0 + sin(_time * 3.0) * 0.4
	if is_instance_valid(_next_preview):
		_next_ring.set_instance_shader_parameter("neon_color", Bubble3D.get_color_value(next_color))
	for i in range(_launcher_rings.size()):
		var ring := _launcher_rings[i]
		var s := 1.0 if i == 0 else -1.0
		ring.rotation = Vector3(sin(_time * 1.3 + i) * 1.2, _time * 2.2 * s, cos(_time * 0.9 + i * 2.0) * 0.6)

func _lowest_bubble_y() -> float:
	var lowest := INF
	for r in range(grid.size()):
		for b in grid[r]:
			if is_instance_valid(b):
				lowest = minf(lowest, grid_to_world(r, 0).y)
				break
	return lowest

func _update_danger(delta: float) -> void:
	var target := 0.0
	var lowest := _lowest_bubble_y()
	if lowest < INF:
		target = clampf((DANGER_Y + 2.0 * ROW_SPACING - lowest) / (2.0 * ROW_SPACING), 0.0, 1.0)
	if game_over:
		target = 1.0
	if stage_cleared:
		target = 0.0
	_danger = lerpf(_danger, target, 1.0 - exp(-delta * 4.0))
	_postfx_mat.set_shader_parameter("danger", _danger * 0.5)
	_backplate_mat.set_shader_parameter("danger", _danger)
	_danger_mat.set_shader_parameter("danger", _danger)
	_nebula_mat.set_shader_parameter("bg_danger", _danger * 0.6)
	_backplate_mat.set_shader_parameter("bg_danger", _danger * 0.6)

func _update_pip_pulse() -> void:
	var left := shots_before_drop - (shots_taken % shots_before_drop)
	var pips := _drop_pips.get_children()
	for i in range(pips.size()):
		var pip := pips[i] as Control
		if i < left:
			if left <= 2:
				var p := 0.6 + 0.4 * sin(_time * 10.0)
				pip.self_modulate = Color(1.0, 0.3 + 0.2 * p, 0.35, 1.0)
			else:
				pip.self_modulate = Color(1, 1, 1, 1)
		else:
			pip.self_modulate = Color(1, 1, 1, 0.12)

# =====================================================================
#  AIM PREVIEW
# =====================================================================
func _collides_at(pos: Vector3) -> bool:
	for r in range(grid.size()):
		var row: Array = grid[r]
		for c in range(row.size()):
			if is_instance_valid(row[c]):
				if pos.distance_to(grid_to_world(r, c)) <= BUBBLE_RADIUS * 1.88:
					return true
	return false

func _compute_trajectory() -> void:
	_traj_points = PackedVector3Array([LAUNCHER_POS])
	var pos := LAUNCHER_POS
	var dir := Vector3(cos(aim_angle), sin(aim_angle), 0.0)
	var lowest_y := _lowest_bubble_y()
	var ceil_y := TOP_Y - ceiling_offset * ROW_SPACING
	for _i in range(500):
		pos += dir * 0.1
		if pos.x >= WALL_X - BUBBLE_RADIUS:
			pos.x = WALL_X - BUBBLE_RADIUS
			dir.x = -absf(dir.x)
			_traj_points.append(pos)
		elif pos.x <= -WALL_X + BUBBLE_RADIUS:
			pos.x = -WALL_X + BUBBLE_RADIUS
			dir.x = absf(dir.x)
			_traj_points.append(pos)
		if pos.y >= ceil_y:
			break
		if pos.y >= lowest_y - 1.0 and _collides_at(pos):
			break
	_traj_points.append(pos)
	_traj_snap = _find_snap_cell(pos)

func _update_aim_visuals() -> void:
	var show := flying_bubble == null and not game_over and not stage_cleared and is_instance_valid(current_bubble)
	if not show:
		for d in _aim_dots:
			d.visible = false
		_ghost.visible = false
		return
	var key := "%.4f_%d_%d" % [aim_angle, _grid_version, ceiling_offset]
	if key != _traj_key:
		_traj_key = key
		_compute_trajectory()
	var col := Bubble3D.get_color_value(current_bubble.color_index)
	var pts := _traj_points
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var s := 0.75 + fmod(_time * 1.3, AIM_DOT_SPACING)
	var seg := 1
	var seg_start := 0.0
	for i in range(AIM_DOT_COUNT):
		var dot := _aim_dots[i]
		if s > total - 0.4 or pts.size() < 2:
			dot.visible = false
			continue
		while seg < pts.size() - 1 and seg_start + pts[seg].distance_to(pts[seg - 1]) < s:
			seg_start += pts[seg].distance_to(pts[seg - 1])
			seg += 1
		var a := pts[seg - 1]
		var b := pts[seg]
		var seg_len := maxf(a.distance_to(b), 0.0001)
		dot.position = a.lerp(b, clampf((s - seg_start) / seg_len, 0.0, 1.0)) + Vector3(0, 0, 0.05)
		dot.visible = true
		var u := s / maxf(total, 0.01)
		var fade := clampf(1.0 - u * 0.55, 0.25, 1.0) * clampf((s - 0.75) / 0.4, 0.0, 1.0)
		dot.scale = Vector3.ONE * lerpf(1.0, 0.7, u)
		dot.set_instance_shader_parameter("tint", Color(col.r, col.g, col.b, fade))
		s += AIM_DOT_SPACING
	if _traj_snap.x >= 0:
		_ghost.visible = true
		_ghost.position = grid_to_world(_traj_snap.x, _traj_snap.y)
		_ghost.set_instance_shader_parameter("tint", Color(col.r, col.g, col.b, 0.9))
	else:
		_ghost.visible = false

# =====================================================================
#  FLIGHT & SNAPPING
# =====================================================================
func _step_flying_bubble(delta: float) -> void:
	var steps := 4
	var sub_dt := delta / float(steps)
	for _i in range(steps):
		flying_bubble.position += fly_vel * sub_dt
		if flying_bubble.position.x >= WALL_X - BUBBLE_RADIUS:
			flying_bubble.position.x = WALL_X - BUBBLE_RADIUS
			fly_vel.x = -absf(fly_vel.x)
			_trigger_bounce_fx(flying_bubble.position + Vector3(BUBBLE_RADIUS, 0, 0), 1)
		elif flying_bubble.position.x <= -WALL_X + BUBBLE_RADIUS:
			flying_bubble.position.x = -WALL_X + BUBBLE_RADIUS
			fly_vel.x = absf(fly_vel.x)
			_trigger_bounce_fx(flying_bubble.position - Vector3(BUBBLE_RADIUS, 0, 0), -1)

		if flying_bubble.position.y >= TOP_Y - ceiling_offset * ROW_SPACING:
			_snap_flying_bubble()
			return
		if _collides_at(flying_bubble.position):
			_snap_flying_bubble()
			return

func _trigger_bounce_fx(impact_pos: Vector3, side: int) -> void:
	AudioManager.play_bounce()
	_add_shake(0.08, 0.07)
	if not is_instance_valid(flying_bubble):
		return
	var col := Bubble3D.get_color_value(flying_bubble.color_index)
	PopEffect.spark_burst(board_root, impact_pos, col, 0.7)
	_bg_impulse(Vector2(-float(side), 0.0), 4.0, 0.8)
	var rail := _rail_right if side > 0 else _rail_left
	rail.set_instance_shader_parameter("hit_pos", impact_pos.y + rail.position.x)
	var tw := rail.create_tween()
	tw.tween_method(func(v: float): rail.set_instance_shader_parameter("hit", v), 1.0, 0.0, 0.6)
	flying_bubble._squash = Vector3(0.72, 1.28, 1.0)
	var tw2 := flying_bubble.create_tween()
	tw2.tween_property(flying_bubble, "_squash", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _find_snap_cell(pos: Vector3) -> Vector2i:
	var best_r := 0
	var best_c := 0
	var best_dist := INF
	for r in range(grid.size() + 1):
		var row_cols := COLS - (r % 2)
		for c in range(row_cols):
			if r < grid.size() and c < grid[r].size() and is_instance_valid(grid[r][c]):
				continue
			var d := pos.distance_to(grid_to_world(r, c))
			if d < best_dist:
				best_dist = d
				best_r = r
				best_c = c
	return Vector2i(best_r, best_c)

func _snap_flying_bubble() -> void:
	var cell := _find_snap_cell(flying_bubble.position)
	var best_r := cell.x
	var best_c := cell.y
	while grid.size() <= best_r:
		var new_row: Array = []
		new_row.resize(COLS - (grid.size() % 2))
		grid.append(new_row)

	_detach_flight_fx(flying_bubble)
	var impact_dir := fly_vel.normalized()
	flying_bubble.grid_row = best_r
	flying_bubble.grid_col = best_c
	flying_bubble.position = grid_to_world(best_r, best_c)
	grid[best_r][best_c] = flying_bubble
	var placed := flying_bubble
	flying_bubble = null
	_grid_version += 1

	placed.land(impact_dir)
	_bg_impulse(Vector2(impact_dir.x, impact_dir.y), 3.5, 0.5)
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b) and b != placed:
				var d := b.position.distance_to(placed.position)
				if d < 2.8:
					var push := (b.position - placed.position).normalized() * 0.6 + impact_dir * 0.4
					b.impact(push.normalized(), (2.8 - d) / 2.8 * 0.1)
	_resolve_matches(placed)

func _resolve_matches(placed: Bubble3D) -> void:
	var matched := _find_color_cluster(placed.grid_row, placed.grid_col, placed.color_index)
	if matched.size() >= 3:
		combo_count += 1
		AudioManager.play_pop(combo_count)
		var origin := placed.position
		var col := Bubble3D.get_color_value(placed.color_index)
		var centroid := Vector3.ZERO
		var fx_power := clampf(1.15 - matched.size() * 0.04, 0.55, 1.0)
		for cell in matched:
			var b: Bubble3D = grid[cell.x][cell.y]
			if is_instance_valid(b):
				centroid += b.position
				b.pop_animate(b.position.distance_to(origin) * 0.045, fx_power)
				grid[cell.x][cell.y] = null
		centroid /= float(matched.size())
		var gained := matched.size() * 10 * combo_count
		score += gained
		_add_shake(0.18, minf(0.1 + combo_count * 0.04, 0.3))
		_fov_punch = minf(0.8 + combo_count * 0.5 + matched.size() * 0.08, 3.0)
		_plate_pulse = minf(0.5 + combo_count * 0.2, 1.2)
		PopEffect.flash_light(board_root, centroid + Vector3(0, 0, 1.6), col, 3.5 + combo_count * 1.0, 0.45, 7.0)
		PopEffect.shockwave(board_root, origin, col, minf(2.6 + matched.size() * 0.18, 6.0))
		var push := Vector2(centroid.x, centroid.y - LAUNCHER_POS.y).normalized()
		_bg_impulse(push, 6.0 + matched.size() * 0.6 + combo_count * 2.0, 1.2 + combo_count * 0.4)
		_bg_ripple(centroid, col, clampf(0.7 + matched.size() * 0.08 + combo_count * 0.2, 0.7, 2.0))
		var popup_txt := "+%d" % gained
		_spawn_score_popup(centroid, popup_txt, col)
		if combo_count >= 2:
			_show_combo(combo_count, col)
		_mascot.react_pop(matched.size(), combo_count, col)
		_drop_floating_bubbles()
		_grid_version += 1
	else:
		combo_count = 0
		_mascot.react_miss()

	shots_taken += 1
	if shots_taken % shots_before_drop == 0:
		ceiling_offset += 1
		_animate_ceiling_drop()

	_update_hud()
	_check_win_lose()
	if not game_over and not stage_cleared:
		_spawn_loaded_bubble()

func _find_color_cluster(start_r: int, start_c: int, target_color: int) -> Array[Vector2i]:
	var visited := {}
	var queue: Array[Vector2i] = [Vector2i(start_r, start_c)]
	var result: Array[Vector2i] = []
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if visited.has(cur):
			continue
		visited[cur] = true
		if cur.x < 0 or cur.x >= grid.size() or cur.y < 0 or cur.y >= grid[cur.x].size():
			continue
		var b: Bubble3D = grid[cur.x][cur.y]
		if not is_instance_valid(b) or b.color_index != target_color:
			continue
		result.append(cur)
		for nb in _get_neighbors(cur.x, cur.y):
			if not visited.has(nb):
				queue.append(nb)
	return result

func _drop_floating_bubbles() -> void:
	var connected := {}
	var queue: Array[Vector2i] = []
	if grid.size() > 0:
		for c in range(grid[0].size()):
			if is_instance_valid(grid[0][c]):
				queue.append(Vector2i(0, c))
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if connected.has(cur):
			continue
		connected[cur] = true
		for nb in _get_neighbors(cur.x, cur.y):
			if nb.x >= 0 and nb.x < grid.size() and nb.y >= 0 and nb.y < grid[nb.x].size():
				if is_instance_valid(grid[nb.x][nb.y]) and not connected.has(nb):
					queue.append(nb)

	var dropped := 0
	var center := Vector3.ZERO
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var cell := Vector2i(r, c)
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b) and not connected.has(cell):
				grid[r][c] = null
				center += b.position
				get_tree().create_timer(randf_range(0.05, 0.2)).timeout.connect(b.start_fall)
				dropped += 1
	if dropped > 0:
		score += dropped * 20
		AudioManager.play_drop()
		_mascot.react_drop(dropped)
		center /= float(dropped)
		_spawn_score_popup(center + Vector3(0, -0.6, 0), "+%d DROP" % (dropped * 20), Color(0.5, 1.0, 0.85))

func _get_neighbors(r: int, c: int) -> Array[Vector2i]:
	var odd := (r % 2) == 1
	var offsets := [
		Vector2i(0, -1), Vector2i(0, 1),
		Vector2i(-1, 0), Vector2i(1, 0),
		Vector2i(-1, 1 if odd else -1),
		Vector2i(1, 1 if odd else -1),
	]
	var out: Array[Vector2i] = []
	for off in offsets:
		out.append(Vector2i(r + off.x, c + off.y))
	return out

func _animate_ceiling_drop() -> void:
	_grid_version += 1
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b):
				var tw := b.create_tween()
				tw.tween_property(b, "position", grid_to_world(r, c), 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var ctw := _ceiling_bar.create_tween()
	ctw.tween_property(_ceiling_bar, "position:y", _ceiling_y(), 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_backplate_mat.set_shader_parameter("ceiling_y", _ceiling_y())
	_ceiling_neon.set_instance_shader_parameter("hit_pos", 0.0 + _ceiling_y())
	var htw := _ceiling_neon.create_tween()
	htw.tween_method(func(v: float): _ceiling_neon.set_instance_shader_parameter("neon_energy", v), 9.0, 3.0, 0.7)
	_plate_pulse = 1.0
	_add_shake(0.3, 0.22)
	_bg_impulse(Vector2.DOWN, 9.0, 1.5)
	AudioManager.play_bounce()
	PopEffect.flash_light(board_root, Vector3(0, _ceiling_y() - 0.5, 1.5), Color(0.6, 0.5, 1.0), 5.0, 0.5, 10.0)

func _check_win_lose() -> void:
	var any_left := false
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b):
				any_left = true
				if grid_to_world(r, c).y <= DANGER_Y:
					_trigger_game_over()
					return
	if not any_left:
		_trigger_stage_clear()

func _trigger_game_over() -> void:
	game_over = true
	AudioManager.play_lose()
	_mascot.react_lose()
	_add_shake(0.5, 0.3)
	_screen_flash = 0.35
	_postfx_mat.set_shader_parameter("flash_color", Color(1.0, 0.1, 0.15))
	if _can_offer_continue():
		# Keep the board so the player can continue after a rewarded ad
		for r in range(grid.size()):
			for c in range(grid[r].size()):
				var b: Bubble3D = grid[r][c]
				if is_instance_valid(b):
					b.flash(0.6)
					b.impact(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0).normalized(), 0.1)
		get_tree().create_timer(0.8).timeout.connect(func(): _show_overlay("GAME OVER", "The bubbles reached the danger line", false, 0))
		return
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b):
				grid[r][c] = null
				get_tree().create_timer(0.25 + (grid.size() - r) * 0.06 + randf() * 0.1).timeout.connect(b.start_fall)
	if is_instance_valid(current_bubble):
		current_bubble.start_fall()
		current_bubble = null
	get_tree().create_timer(0.9).timeout.connect(func(): _show_overlay("GAME OVER", "The bubbles reached the danger line", false, 0))

func _trigger_stage_clear() -> void:
	stage_cleared = true
	_clears_since_ad += 1
	var prev_best: int = GameState.high_scores.get(GameState.current_stage, 0)
	GameState.unlock_next_stage(GameState.current_stage, score)
	AudioManager.play_win()
	_mascot.react_win()
	_screen_flash = 0.4
	_postfx_mat.set_shader_parameter("flash_color", Color(1.0, 0.95, 0.8))
	_fov_punch = 3.0
	_bg_ripple(Vector3(0, 0, 0), Color(1.0, 0.9, 0.6), 2.2)
	_bg_impulse(Vector2.UP, 10.0, 0.0)
	for p in [Vector3(0, -2.0, 0.5), Vector3(-3.0, -1.0, 0.5), Vector3(3.0, -1.0, 0.5)]:
		PopEffect.spawn_confetti(board_root, p)
	PopEffect.flash_light(board_root, Vector3(0, 0, 3.0), Color(1.0, 0.9, 0.6), 8.0, 1.2, 14.0)
	var stars := 1
	if score >= _initial_bubbles * 14:
		stars += 1
	if score >= _initial_bubbles * 22:
		stars += 1
	var msg := "Score  %d" % score
	if GameState.current_stage == GameState.TOTAL_STAGES:
		msg = "All 30 stages complete!  Score %d" % score
	var best_txt := "NEW BEST!" if score > prev_best else "Best  %d" % prev_best
	get_tree().create_timer(0.7).timeout.connect(func():
		_show_overlay("STAGE CLEAR!", msg, GameState.current_stage < GameState.TOTAL_STAGES, stars)
		_overlay_best.text = best_txt
	)

# =====================================================================
#  FEEDBACK UI
# =====================================================================
func _show_overlay(title: String, sub: String, show_next: bool, stars: int) -> void:
	_overlay_title.text = title
	var win := stars > 0
	_overlay_title.add_theme_color_override("font_color", C_GOLD if win else Color(1.0, 0.35, 0.4))
	_overlay_sub.text = sub
	_overlay_best.text = ""
	_btn_next.visible = show_next
	_btn_continue.visible = (not win) and game_over and _can_offer_continue()
	_overlay_stars[0].get_parent().visible = win
	_pop_in(_overlay_root)
	await get_tree().process_frame
	_overlay_card.pivot_offset = _overlay_card.size * 0.5
	_overlay_card.scale = Vector2.ONE * 0.8
	var tw := _overlay_card.create_tween()
	tw.tween_property(_overlay_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in range(3):
		var st := _overlay_stars[i]
		st.pivot_offset = st.size * 0.5
		st.scale = Vector2.ZERO
		var lit := i < stars
		st.add_theme_color_override("font_color", C_GOLD if lit else Color(0.25, 0.3, 0.45))
		var stw := st.create_tween()
		stw.tween_interval(0.3 + i * 0.18)
		stw.tween_property(st, "scale", Vector2.ONE * (1.25 if lit else 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(st, "scale", Vector2.ONE, 0.12)
		if lit:
			stw.tween_callback(func(): AudioManager.play_bounce())

# =====================================================================
#  ADS (Unity Ads via the Ads autoload; no-ops on desktop)
# =====================================================================
func _can_offer_continue() -> bool:
	return not _continue_used and Ads.is_rewarded_ready()

func _on_continue_pressed() -> void:
	_btn_continue.disabled = true
	Ads.show_rewarded()
	var completed: bool = await Ads.rewarded_finished
	_btn_continue.disabled = false
	if completed:
		_revive()

## Second chance: clear the rows closest to the danger line and reset the drop counter.
func _revive() -> void:
	_continue_used = true
	game_over = false
	_overlay_root.visible = false
	_postfx_mat.set_shader_parameter("flash_color", Color(1.0, 0.95, 0.8))
	_screen_flash = 0.3
	var limit := DANGER_Y + ROW_SPACING * 2.6
	var cleared := 0
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b) and grid_to_world(r, c).y <= limit:
				b.pop_animate(cleared * 0.03, 0.6)
				grid[r][c] = null
				cleared += 1
	_drop_floating_bubbles()
	shots_taken = 0
	_grid_version += 1
	_mascot.reset()
	_mascot.react_pop(cleared, 2, Color(1.0, 0.85, 0.4))
	PopEffect.flash_light(board_root, Vector3(0, DANGER_Y + 1.5, 1.5), Color(1.0, 0.85, 0.5), 7.0, 0.8, 10.0)
	_bg_ripple(Vector3(0, DANGER_Y + 1.5, 0), Color(1.0, 0.85, 0.4), 1.6)
	AudioManager.play_win()
	_update_hud()
	_check_win_lose()
	if not game_over and not stage_cleared and not is_instance_valid(current_bubble):
		_spawn_loaded_bubble()

func _on_next_pressed() -> void:
	var next_s := mini(GameState.current_stage + 1, GameState.TOTAL_STAGES)
	if _clears_since_ad >= 3 and Ads.is_interstitial_ready():
		_clears_since_ad = 0
		Ads.show_interstitial()
		await Ads.interstitial_finished
	load_stage(next_s)

func _show_consent_prompt() -> void:
	_consent_root = Control.new()
	_full_rect(_consent_root)
	_ui_root.add_child(_consent_root)
	var dim := ColorRect.new()
	_full_rect(dim)
	dim.color = Color(0.0, 0.01, 0.04, 0.7)
	_consent_root.add_child(dim)
	var center := CenterContainer.new()
	_full_rect(center)
	_consent_root.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(500, 0)
	var st := _style(Color(0.04, 0.07, 0.16, 0.96), Color(0.35, 0.8, 1.0, 0.9), 24, 3, Color(0.2, 0.6, 1.0, 0.35), 24)
	st.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(_label("Support Bubble Shooter 3D", 28, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var body := _label("This game is free and shows a few ads from Unity Ads.\nMay our ad partner use data from your device to show ads that are more relevant to you? You can still play either way.", 17, Color(0.85, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(440, 0)
	v.add_child(body)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var yes := _button("YES, PERSONALISE", Vector2(210, 52), 17)
	var no := _button("NO THANKS", Vector2(170, 52), 17)
	h.add_child(yes)
	h.add_child(no)
	yes.pressed.connect(_on_consent_chosen.bind(true))
	no.pressed.connect(_on_consent_chosen.bind(false))
	_pop_in(_consent_root)

func _on_consent_chosen(personalized: bool) -> void:
	Ads.set_consent(personalized)
	if is_instance_valid(_consent_root):
		_consent_root.queue_free()

func _show_combo(n: int, col: Color) -> void:
	_combo_label.text = "COMBO ×%d" % n
	_combo_label.add_theme_color_override("font_color", col.lightened(0.35))
	_combo_label.add_theme_color_override("font_outline_color", col.darkened(0.7))
	_combo_label.visible = true
	_combo_label.pivot_offset = _combo_label.size * 0.5
	_combo_label.scale = Vector2.ONE * 0.3
	_combo_label.modulate.a = 1.0
	var tw := _combo_label.create_tween()
	tw.tween_property(_combo_label, "scale", Vector2.ONE * 1.15, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_combo_label, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.45)
	tw.tween_property(_combo_label, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _combo_label.visible = false)

func _show_banner(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2.ONE * 1.3
	var tw := _banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_banner, "modulate:a", 1.0, 0.25)
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.9)
	tw.chain().tween_property(_banner, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(func(): _banner.visible = false)

func _spawn_score_popup(pos: Vector3, text: String, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font = _get_font()
	lbl.font_size = 72
	lbl.modulate = col.lightened(0.3)
	lbl.outline_modulate = col.darkened(0.75)
	lbl.outline_size = 16
	lbl.no_depth_test = true
	lbl.position = pos + Vector3(0, 0, 1.0)
	lbl.scale = Vector3.ONE * 0.4
	board_root.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "scale", Vector3.ONE * 1.1, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector3.ONE, 0.08)
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.3, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5).set_delay(0.3)
	tw.tween_property(lbl, "outline_modulate:a", 0.0, 0.5).set_delay(0.3)
	tw.chain().tween_callback(lbl.queue_free)

func _update_hud() -> void:
	pass # Score count-up and drop pips are animated every frame in _process.
