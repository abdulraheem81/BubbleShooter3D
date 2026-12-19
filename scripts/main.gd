extends Node3D

const COLS := 9
const BUBBLE_RADIUS := 0.46
const COL_SPACING := 1.0
const ROW_SPACING := 0.87
const WALL_X := 4.72
const TOP_Y := 5.8
const LAUNCHER_POS := Vector3(0.0, -5.8, 0.0)
const DANGER_Y := -4.5
const SHOOT_SPEED := 22.0

@onready var board_root: Node3D = $BoardRoot
@onready var ui_layer: CanvasLayer = $UI
@onready var camera: Camera3D = $Camera3D

var grid: Array = [] # Array of Array[Bubble3D or null]
var ceiling_offset: int = 0
var active_colors: int = 3
var shots_before_drop: int = 8
var shots_taken: int = 0
var score: int = 0
var combo_count: int = 0
var game_over: bool = false
var stage_cleared: bool = false

var current_bubble: Bubble3D = null
var next_color: int = 0
var flying_bubble: Bubble3D = null
var fly_vel: Vector3 = Vector3.ZERO
var aim_angle: float = PI * 0.5

var _launcher_pivot: Node3D
var _aim_dots: Array[MeshInstance3D] = []
var _next_preview: Bubble3D = null

# UI references
var _lbl_stage: Label
var _lbl_score: Label
var _lbl_drop: Label
var _btn_mute: Button
var _overlay_panel: PanelContainer
var _overlay_title: Label
var _overlay_sub: Label
var _btn_next: Button
var _btn_retry: Button
var _stage_select_panel: PanelContainer
var _stage_grid: GridContainer

func _ready() -> void:
	_build_launcher()
	_build_aim_dots()
	_build_ui()
	load_stage(GameState.current_stage)

func _build_launcher() -> void:
	_launcher_pivot = Node3D.new()
	_launcher_pivot.position = LAUNCHER_POS
	board_root.add_child(_launcher_pivot)

	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.34
	cyl.height = 1.3
	barrel.mesh = cyl
	barrel.position = Vector3(0, 0.55, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.85, 1.0)
	mat.metallic = 0.85
	mat.roughness = 0.2
	barrel.material_override = mat
	_launcher_pivot.add_child(barrel)

func _build_aim_dots() -> void:
	for i in range(18):
		var dot := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.09
		s.height = 0.18
		dot.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1, 1, 1, 0.75)
		mat.emission_enabled = true
		mat.emission = Color(0.6, 0.9, 1.0)
		mat.emission_energy_multiplier = 1.4
		dot.material_override = mat
		board_root.add_child(dot)
		_aim_dots.append(dot)

func _build_ui() -> void:
	# Top HUD
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 16
	top_bar.offset_right = -16
	top_bar.offset_top = 14
	top_bar.offset_bottom = 68
	top_bar.add_theme_constant_override("separation", 12)
	ui_layer.add_child(top_bar)

	_lbl_stage = Label.new()
	_lbl_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_stage.add_theme_font_size_override("font_size", 22)
	top_bar.add_child(_lbl_stage)

	_lbl_score = Label.new()
	_lbl_score.add_theme_font_size_override("font_size", 22)
	top_bar.add_child(_lbl_score)

	_lbl_drop = Label.new()
	_lbl_drop.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_lbl_drop)

	var btn_stages := Button.new()
	btn_stages.text = "Stages"
	btn_stages.pressed.connect(_show_stage_select)
	top_bar.add_child(btn_stages)

	var btn_restart := Button.new()
	btn_restart.text = "Restart"
	btn_restart.pressed.connect(func(): load_stage(GameState.current_stage))
	top_bar.add_child(btn_restart)

	_btn_mute = Button.new()
	_btn_mute.text = "Mute" if not GameState.muted else "Unmute"
	_btn_mute.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_btn_mute.text = "Unmute" if m else "Mute"
	)
	top_bar.add_child(_btn_mute)

	# Bottom hint
	var hint := Label.new()
	hint.text = "Aim: Mouse / Touch   |   Shoot: Click / Tap   |   Swap: Right-Click / Space"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_bottom = -12
	hint.offset_top = -40
	hint.add_theme_font_size_override("font_size", 15)
	hint.modulate = Color(0.8, 0.85, 1.0, 0.75)
	ui_layer.add_child(hint)

	# Win / Lose Overlay
	_overlay_panel = PanelContainer.new()
	_overlay_panel.set_anchors_preset(Control.PRESET_CENTER)
	_overlay_panel.custom_minimum_size = Vector2(420, 260)
	_overlay_panel.offset_left = -210
	_overlay_panel.offset_right = 210
	_overlay_panel.offset_top = -130
	_overlay_panel.offset_bottom = 130
	_overlay_panel.visible = false
	ui_layer.add_child(_overlay_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_overlay_panel.add_child(vbox)

	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 32)
	vbox.add_child(_overlay_title)

	_overlay_sub = Label.new()
	_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_sub.add_theme_font_size_override("font_size", 20)
	vbox.add_child(_overlay_sub)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	_btn_next = Button.new()
	_btn_next.text = "Next Stage"
	_btn_next.custom_minimum_size = Vector2(130, 44)
	_btn_next.pressed.connect(func():
		var next_s := mini(GameState.current_stage + 1, GameState.TOTAL_STAGES)
		load_stage(next_s)
	)
	hbox.add_child(_btn_next)

	_btn_retry = Button.new()
	_btn_retry.text = "Retry"
	_btn_retry.custom_minimum_size = Vector2(110, 44)
	_btn_retry.pressed.connect(func(): load_stage(GameState.current_stage))
	hbox.add_child(_btn_retry)

	var btn_menu := Button.new()
	btn_menu.text = "Stages"
	btn_menu.custom_minimum_size = Vector2(110, 44)
	btn_menu.pressed.connect(_show_stage_select)
	hbox.add_child(btn_menu)

	# Stage Select Overlay (30 stages)
	_stage_select_panel = PanelContainer.new()
	_stage_select_panel.set_anchors_preset(Control.PRESET_CENTER)
	_stage_select_panel.custom_minimum_size = Vector2(560, 620)
	_stage_select_panel.offset_left = -280
	_stage_select_panel.offset_right = 280
	_stage_select_panel.offset_top = -310
	_stage_select_panel.offset_bottom = 310
	_stage_select_panel.visible = false
	ui_layer.add_child(_stage_select_panel)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 12)
	_stage_select_panel.add_child(svbox)

	var stitle := Label.new()
	stitle.text = "Select Stage (1 - 30)"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.add_theme_font_size_override("font_size", 28)
	svbox.add_child(stitle)

	_stage_grid = GridContainer.new()
	_stage_grid.columns = 5
	_stage_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_grid.add_theme_constant_override("h_separation", 8)
	_stage_grid.add_theme_constant_override("v_separation", 8)
	svbox.add_child(_stage_grid)

	var btn_close := Button.new()
	btn_close.text = "Close"
	btn_close.pressed.connect(func(): _stage_select_panel.visible = false)
	svbox.add_child(btn_close)

func _show_stage_select() -> void:
	for c in _stage_grid.get_children():
		c.queue_free()
	for s in range(1, GameState.TOTAL_STAGES + 1):
		var b := Button.new()
		var unlocked := s <= GameState.unlocked_stage
		b.text = str(s) if unlocked else "🔒 " + str(s)
		b.disabled = not unlocked
		b.custom_minimum_size = Vector2(90, 56)
		var stage_idx := s
		b.pressed.connect(func():
			_stage_select_panel.visible = false
			load_stage(stage_idx)
		)
		_stage_grid.add_child(b)
	_stage_select_panel.visible = true

func load_stage(stage_num: int) -> void:
	GameState.current_stage = stage_num
	_overlay_panel.visible = false
	_stage_select_panel.visible = false
	game_over = false
	stage_cleared = false
	ceiling_offset = 0
	shots_taken = 0
	score = 0
	combo_count = 0

	# Clear existing bubbles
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

	for r in range(raw_grid.size()):
		var row_nodes: Array = []
		var raw_row: Array = raw_grid[r]
		for c in range(raw_row.size()):
			var col_idx: int = raw_row[c]
			if col_idx >= 0:
				var b := _spawn_bubble(col_idx, grid_to_world(r, c))
				b.grid_row = r
				b.grid_col = c
				row_nodes.append(b)
			else:
				row_nodes.append(null)
		grid.append(row_nodes)

	_lbl_stage.text = "Stage %d/30: %s" % [stage_num, data["name"]]
	next_color = _pick_available_color()
	_spawn_loaded_bubble()
	_update_hud()

func _spawn_bubble(col_idx: int, pos: Vector3) -> Bubble3D:
	var b := Bubble3D.new()
	b.color_index = col_idx
	b.position = pos
	board_root.add_child(b)
	return b

func _spawn_loaded_bubble() -> void:
	current_bubble = _spawn_bubble(next_color, LAUNCHER_POS)
	next_color = _pick_available_color()
	if is_instance_valid(_next_preview):
		_next_preview.queue_free()
	_next_preview = _spawn_bubble(next_color, Vector3(-3.4, -5.8, 0.0))
	_next_preview.scale = Vector3.ONE * 0.72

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

func _input(event: InputEvent) -> void:
	if game_over or stage_cleared or _stage_select_panel.visible:
		return

	if event is InputEventMouseMotion:
		_update_aim(event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_update_aim(event.position)
			_shoot()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_swap_bubble()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		_swap_bubble()

func _swap_bubble() -> void:
	if flying_bubble != null or not is_instance_valid(current_bubble):
		return
	var tmp := current_bubble.color_index
	current_bubble.set_color_index(next_color)
	next_color = tmp
	if is_instance_valid(_next_preview):
		_next_preview.set_color_index(next_color)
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
	fly_vel = Vector3(cos(aim_angle), sin(aim_angle), 0.0) * SHOOT_SPEED
	AudioManager.play_shoot()

func _process(delta: float) -> void:
	_update_aim_dots()
	if flying_bubble != null:
		_step_flying_bubble(delta)

func _update_aim_dots() -> void:
	var show_dots := (flying_bubble == null and not game_over and not stage_cleared)
	var pos := LAUNCHER_POS
	var dir := Vector3(cos(aim_angle), sin(aim_angle), 0.0)
	var step_dist := 0.55
	for i in range(_aim_dots.size()):
		var dot := _aim_dots[i]
		dot.visible = show_dots
		if not show_dots:
			continue
		pos += dir * step_dist
		if pos.x > WALL_X - BUBBLE_RADIUS:
			pos.x = (WALL_X - BUBBLE_RADIUS) - (pos.x - (WALL_X - BUBBLE_RADIUS))
			dir.x = -absf(dir.x)
		elif pos.x < -WALL_X + BUBBLE_RADIUS:
			pos.x = (-WALL_X + BUBBLE_RADIUS) + ((-WALL_X + BUBBLE_RADIUS) - pos.x)
			dir.x = absf(dir.x)
		dot.position = pos

func _step_flying_bubble(delta: float) -> void:
	var steps := 3
	var sub_dt := delta / float(steps)
	for _i in range(steps):
		flying_bubble.position += fly_vel * sub_dt
		if flying_bubble.position.x >= WALL_X - BUBBLE_RADIUS:
			flying_bubble.position.x = WALL_X - BUBBLE_RADIUS
			fly_vel.x = -absf(fly_vel.x)
			AudioManager.play_bounce()
		elif flying_bubble.position.x <= -WALL_X + BUBBLE_RADIUS:
			flying_bubble.position.x = -WALL_X + BUBBLE_RADIUS
			fly_vel.x = absf(fly_vel.x)
			AudioManager.play_bounce()

		if flying_bubble.position.y >= TOP_Y - ceiling_offset * ROW_SPACING:
			_snap_flying_bubble()
			return

		for row in grid:
			for b in row:
				if is_instance_valid(b):
					if flying_bubble.position.distance_to(b.position) <= BUBBLE_RADIUS * 1.88:
						_snap_flying_bubble()
						return

func _snap_flying_bubble() -> void:
	var best_r := 0
	var best_c := 0
	var best_dist := INF
	var max_r := grid.size() + 1
	for r in range(max_r):
		var row_cols := COLS - (r % 2)
		for c in range(row_cols):
			if r < grid.size() and c < grid[r].size() and is_instance_valid(grid[r][c]):
				continue
			var wp := grid_to_world(r, c)
			var d := flying_bubble.position.distance_to(wp)
			if d < best_dist:
				best_dist = d
				best_r = r
				best_c = c

	while grid.size() <= best_r:
		var new_row: Array = []
		new_row.resize(COLS - (grid.size() % 2))
		grid.append(new_row)

	flying_bubble.grid_row = best_r
	flying_bubble.grid_col = best_c
	flying_bubble.position = grid_to_world(best_r, best_c)
	grid[best_r][best_c] = flying_bubble
	var placed := flying_bubble
	flying_bubble = null

	_resolve_matches(placed)

func _resolve_matches(placed: Bubble3D) -> void:
	var matched := _find_color_cluster(placed.grid_row, placed.grid_col, placed.color_index)
	if matched.size() >= 3:
		combo_count += 1
		AudioManager.play_pop(combo_count)
		for cell in matched:
			var b: Bubble3D = grid[cell.x][cell.y]
			if is_instance_valid(b):
				PopEffect.spawn(board_root, b.position, Bubble3D.get_color_value(b.color_index))
				b.pop_animate()
				grid[cell.x][cell.y] = null
		score += matched.size() * 10 * combo_count
		_drop_floating_bubbles()
	else:
		combo_count = 0

	shots_taken += 1
	if shots_taken % shots_before_drop == 0:
		ceiling_offset += 1
		_refresh_grid_positions()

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
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var cell := Vector2i(r, c)
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b) and not connected.has(cell):
				grid[r][c] = null
				b.start_fall()
				dropped += 1

	if dropped > 0:
		score += dropped * 20
		AudioManager.play_drop()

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

func _refresh_grid_positions() -> void:
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b):
				b.position = grid_to_world(r, c)

func _check_win_lose() -> void:
	var any_left := false
	for r in range(grid.size()):
		for c in range(grid[r].size()):
			var b: Bubble3D = grid[r][c]
			if is_instance_valid(b):
				any_left = true
				if b.position.y <= DANGER_Y:
					game_over = true
					AudioManager.play_lose()
					_show_overlay("Game Over", "Bubbles reached the danger line!", false)
					return

	if not any_left:
		stage_cleared = true
		GameState.unlock_next_stage(GameState.current_stage, score)
		AudioManager.play_win()
		var msg := "Score: %d" % score
		if GameState.current_stage == GameState.TOTAL_STAGES:
			msg = "All 30 Stages Complete! Score: %d" % score
		_show_overlay("Stage %d Cleared!" % GameState.current_stage, msg, GameState.current_stage < GameState.TOTAL_STAGES)

func _show_overlay(title: String, sub: String, show_next: bool) -> void:
	_overlay_title.text = title
	_overlay_sub.text = sub
	_btn_next.visible = show_next
	_overlay_panel.visible = true

func _update_hud() -> void:
	_lbl_score.text = "Score: %d" % score
	var left := shots_before_drop - (shots_taken % shots_before_drop)
	_lbl_drop.text = "Drop in: %d" % left
