extends Node3D
class_name KnockoutArena

const KnockoutPenguin := preload("res://KnockoutPenguin.gd")

## KnockoutArena.gd
## Roblox-inspired "Knockout!" Penguin Ice Battle:
## 1. Unique Penguin Color Draft (taken colors darken and lock out)
## 2. Aim Arrow + Power 1..10 bar (Q / E / Click / Mouse aim)
## 3. Reveal All Aims simultaneously -> Launch Penguins -> Knockback & Edge Fallouts
## 4. Shrinking Studded Ice Platform each round

const PENGUIN_COLORS: Array[Dictionary] = [
	{ "id": "cyan", "name": "Ice Cyan", "color": Color(0.08, 0.85, 1.0) },
	{ "id": "red", "name": "Crimson", "color": Color(0.90, 0.16, 0.16) },
	{ "id": "blue", "name": "Royal Blue", "color": Color(0.16, 0.44, 0.96) },
	{ "id": "yellow", "name": "Gold", "color": Color(1.0, 0.82, 0.12) },
	{ "id": "pink", "name": "Bubblegum", "color": Color(0.96, 0.28, 0.68) },
	{ "id": "green", "name": "Emerald", "color": Color(0.14, 0.80, 0.34) },
	{ "id": "purple", "name": "Violet", "color": Color(0.60, 0.22, 0.92) },
	{ "id": "orange", "name": "Tangerine", "color": Color(1.0, 0.48, 0.08) },
	{ "id": "teal", "name": "Mint Teal", "color": Color(0.08, 0.72, 0.65) },
	{ "id": "lime", "name": "Electric Lime", "color": Color(0.55, 0.88, 0.12) },
	{ "id": "coral", "name": "Coral", "color": Color(0.98, 0.44, 0.48) },
	{ "id": "black", "name": "Classic Black", "color": Color(0.12, 0.14, 0.18) }
]

const BOT_NAMES: Array[String] = [
	"ChillyPaws", "FrostyBoi", "IceKing", "WaddleAce",
	"SnowNinja", "Blizzard", "SlideMaster"
]

enum Phase { DRAFT, AIMING, REVEALING, LAUNCHING, RESOLUTION, GAME_OVER }

var current_phase: Phase = Phase.DRAFT
var current_round: int = 0
var arena_half_size: float = 8.8
const MIN_HALF_SIZE: float = 3.6

var _penguins: Array[KnockoutPenguin] = []
var _player_penguin: KnockoutPenguin
var _player_power: int = 6
var _player_aim_angle: float = 0.0

# Color Draft state
var _taken_colors: Dictionary = {}  # color_id -> owner_name
var _color_buttons: Dictionary = {} # color_id -> Button
var _player_chosen_color_id: String = ""
var _draft_timer: float = 10.0
var _bot_draft_timer: float = 0.65
var _bots_drafted: int = 0

var _phase_timer: float = 0.0
var _session_token: int = 0

# 3D Scene refs
var _camera: Camera3D
var _ice_platform: Node3D
var _ice_top_mesh: MeshInstance3D
var _ice_base_mesh: MeshInstance3D

# UI refs
var _ui_layer: CanvasLayer
var _banner_title: Label
var _round_pill: Label
var _coins_badge: Label
var _alive_badge: Label
var _power_panel: Control
var _power_label: Label
var _power_segments: Array[Button] = []
var _draft_panel: PanelContainer
var _draft_timer_label: Label
var _end_panel: PanelContainer
var _end_title_label: Label
var _end_sub_label: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_3d_world()
	_build_ui()
	_start_color_draft()


func _process(delta: float) -> void:
	match current_phase:
		Phase.DRAFT:
			_process_draft(delta)
		Phase.AIMING:
			_process_aiming(delta)
		Phase.LAUNCHING:
			_process_launching(delta)


func _unhandled_input(event: InputEvent) -> void:
	if current_phase != Phase.AIMING:
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_Q:
			_set_player_power(_player_power - 1)
		elif event.keycode == KEY_E:
			_set_player_power(_player_power + 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_player_power(_player_power + 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_player_power(_player_power - 1)


# ══════════════════════════════════════════════════════════════════════════════
#  3D ICE ARENA & WORLD CONSTRUCTION (From Screenshots)
# ══════════════════════════════════════════════════════════════════════════════

func _build_3d_world() -> void:
	# Sky & Environment
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.66, 0.96)
	sky_mat.sky_horizon_color = Color(0.75, 0.90, 1.0)
	sky_mat.ground_bottom_color = Color(0.22, 0.54, 0.90)
	sky_mat.ground_horizon_color = Color(0.65, 0.84, 0.98)
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.82, 0.96)
	env.environment = environment
	add_child(env)

	# Sun Light
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_color = Color(1.0, 0.98, 0.94)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	# High-angle Camera (matching Screenshot 2)
	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.current = true
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 13.5, 13.5), Vector3(0.0, 0.3, 0.0), Vector3.UP)

	# Bright Icy Ocean Plane below
	var water := MeshInstance3D.new()
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(220.0, 220.0)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.24, 0.58, 0.94)
	water_mat.roughness = 0.25
	water_plane.material = water_mat
	water.mesh = water_plane
	water.position = Vector3(0.0, -2.4, 0.0)
	add_child(water)

	# Surrounding Snowy Iceberg Mountains (like Screenshot 2)
	_build_icebergs()

	# Studded Ice Platform
	_ice_platform = Node3D.new()
	add_child(_ice_platform)

	var stud_tex := _create_roblox_stud_texture()

	_ice_top_mesh = MeshInstance3D.new()
	var top_box := BoxMesh.new()
	top_box.size = Vector3(2.0, 0.35, 2.0)
	var top_mat := StandardMaterial3D.new()
	top_mat.albedo_color = Color(0.76, 0.89, 1.0)
	top_mat.albedo_texture = stud_tex
	top_mat.uv1_scale = Vector3(14.0, 14.0, 14.0)
	top_mat.roughness = 0.28
	top_box.material = top_mat
	_ice_top_mesh.mesh = top_box
	_ice_top_mesh.position = Vector3(0.0, -0.175, 0.0)
	_ice_platform.add_child(_ice_top_mesh)

	_ice_base_mesh = MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(2.02, 1.6, 2.02)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.36, 0.64, 0.92)
	base_mat.roughness = 0.45
	base_box.material = base_mat
	_ice_base_mesh.mesh = base_box
	_ice_base_mesh.position = Vector3(0.0, -1.15, 0.0)
	_ice_platform.add_child(_ice_base_mesh)

	_apply_arena_size(arena_half_size)


func _create_roblox_stud_texture() -> ImageTexture:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.78, 0.90, 1.0, 1.0))

	var center := Vector2(16, 16)
	for y in size:
		for x in size:
			var dist := Vector2(x, y).distance_to(center)
			if dist < 9.5 and dist > 7.5:
				img.set_pixel(x, y, Color(0.58, 0.74, 0.92, 1.0))
			elif dist <= 7.5:
				img.set_pixel(x, y, Color(0.88, 0.95, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


func _build_icebergs() -> void:
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.88, 0.94, 1.0)
	snow_mat.roughness = 0.75

	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.52, 0.76, 0.96)
	ice_mat.roughness = 0.55

	var count := 18
	for i in count:
		var ang := (TAU / float(count)) * float(i)
		var dist := randf_range(24.0, 38.0)
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		var w := randf_range(6.0, 12.0)
		var h := randf_range(5.0, 14.0)
		box.size = Vector3(w, h, w * 0.9)
		box.material = snow_mat if (i % 2 == 0) else ice_mat
		m.mesh = box
		m.position = Vector3(sin(ang) * dist, h * 0.25 - 2.2, cos(ang) * dist)
		m.rotation_degrees = Vector3(randf_range(-8.0, 8.0), randf_range(0.0, 360.0), randf_range(-8.0, 8.0))
		add_child(m)


func _apply_arena_size(half_s: float) -> void:
	arena_half_size = half_s
	if is_instance_valid(_ice_platform):
		_ice_platform.scale = Vector3(half_s, 1.0, half_s)
	var top_box := _ice_top_mesh.mesh as BoxMesh
	if top_box and top_box.material is StandardMaterial3D:
		var mat := top_box.material as StandardMaterial3D
		var tiles := maxf(4.0, half_s * 1.6)
		mat.uv1_scale = Vector3(tiles, tiles, tiles)


# ══════════════════════════════════════════════════════════════════════════════
#  HUD & OVERLAY UI (Matching Knockout Screenshots)
# ══════════════════════════════════════════════════════════════════════════════

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	# ── Top-Center Banner ("Launching Penguins!" + "Round X") ─────────────────
	var top_vbox := VBoxContainer.new()
	top_vbox.anchor_left = 0.5
	top_vbox.anchor_top = 0.0
	top_vbox.anchor_right = 0.5
	top_vbox.offset_left = -260.0
	top_vbox.offset_top = 14.0
	top_vbox.offset_right = 260.0
	top_vbox.offset_bottom = 105.0
	top_vbox.add_theme_constant_override("separation", 6)
	_ui_layer.add_child(top_vbox)

	var banner_panel := PanelContainer.new()
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.24, 0.68, 0.98, 0.86)
	b_style.set_corner_radius_all(12)
	b_style.border_width_left = 2
	b_style.border_width_top = 2
	b_style.border_width_right = 2
	b_style.border_width_bottom = 2
	b_style.border_color = Color(0.70, 0.92, 1.0, 0.9)
	b_style.content_margin_left = 18
	b_style.content_margin_right = 18
	b_style.content_margin_top = 6
	b_style.content_margin_bottom = 6
	banner_panel.add_theme_stylebox_override("panel", b_style)
	top_vbox.add_child(banner_panel)

	_banner_title = Label.new()
	_banner_title.text = "Choose Your Penguin Color!"
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 26)
	_banner_title.add_theme_color_override("font_color", Color.WHITE)
	_banner_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_banner_title.add_theme_constant_override("shadow_offset_x", 2)
	_banner_title.add_theme_constant_override("shadow_offset_y", 2)
	banner_panel.add_child(_banner_title)

	var round_center := CenterContainer.new()
	top_vbox.add_child(round_center)

	var r_panel := PanelContainer.new()
	var r_style := b_style.duplicate() as StyleBoxFlat
	r_style.set_corner_radius_all(8)
	r_style.content_margin_left = 14
	r_style.content_margin_right = 14
	r_style.content_margin_top = 3
	r_style.content_margin_bottom = 3
	r_panel.add_theme_stylebox_override("panel", r_style)
	round_center.add_child(r_panel)

	_round_pill = Label.new()
	_round_pill.text = "Color Draft"
	_round_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_pill.add_theme_font_size_override("font_size", 16)
	_round_pill.add_theme_color_override("font_color", Color.WHITE)
	r_panel.add_child(_round_pill)

	# ── Top-Left: Coins/Ice + Alive + Back to Lobby ──────────────────────────
	var tl_vbox := VBoxContainer.new()
	tl_vbox.anchor_left = 0.0
	tl_vbox.anchor_top = 0.0
	tl_vbox.offset_left = 18.0
	tl_vbox.offset_top = 18.0
	tl_vbox.add_theme_constant_override("separation", 8)
	_ui_layer.add_child(tl_vbox)

	var coins_panel := PanelContainer.new()
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.24, 0.72, 0.98, 0.9)
	c_style.set_corner_radius_all(10)
	c_style.border_width_left = 2
	c_style.border_width_top = 2
	c_style.border_width_right = 2
	c_style.border_width_bottom = 2
	c_style.border_color = Color.WHITE
	c_style.content_margin_left = 12
	c_style.content_margin_right = 12
	c_style.content_margin_top = 6
	c_style.content_margin_bottom = 6
	coins_panel.add_theme_stylebox_override("panel", c_style)
	tl_vbox.add_child(coins_panel)

	_coins_badge = Label.new()
	_coins_badge.text = "🧊 %d Coins" % (UserProfile.coins if UserProfile else 0)
	_coins_badge.add_theme_font_size_override("font_size", 16)
	_coins_badge.add_theme_color_override("font_color", Color.WHITE)
	coins_panel.add_child(_coins_badge)

	_alive_badge = Label.new()
	_alive_badge.text = "Penguins Alive: 8"
	_alive_badge.add_theme_font_size_override("font_size", 15)
	_alive_badge.add_theme_color_override("font_color", Color.WHITE)
	_alive_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_alive_badge.add_theme_constant_override("shadow_offset_x", 2)
	_alive_badge.add_theme_constant_override("shadow_offset_y", 2)
	tl_vbox.add_child(_alive_badge)

	var back_btn := Button.new()
	back_btn.text = "← Lobby"
	back_btn.custom_minimum_size = Vector2(115, 36)
	var bk_s := StyleBoxFlat.new()
	bk_s.bg_color = Color(0.15, 0.17, 0.22, 0.88)
	bk_s.set_corner_radius_all(8)
	back_btn.add_theme_stylebox_override("normal", bk_s)
	back_btn.add_theme_color_override("font_color", Color.WHITE)
	back_btn.pressed.connect(func():
		_session_token += 1
		get_tree().change_scene_to_file("res://Lobby.tscn")
	)
	tl_vbox.add_child(back_btn)

	# ── Bottom-Center: Power Bar ("Power 6", Q / E, 10 colored segments) ─────
	_power_panel = VBoxContainer.new()
	_power_panel.anchor_left = 0.5
	_power_panel.anchor_top = 1.0
	_power_panel.anchor_right = 0.5
	_power_panel.anchor_bottom = 1.0
	_power_panel.offset_left = -280.0
	_power_panel.offset_top = -105.0
	_power_panel.offset_right = 280.0
	_power_panel.offset_bottom = -16.0
	_power_panel.add_theme_constant_override("separation", 6)
	_power_panel.visible = false
	_ui_layer.add_child(_power_panel)

	var pwr_center := CenterContainer.new()
	_power_panel.add_child(pwr_center)

	var pwr_pill := PanelContainer.new()
	var pp_s := StyleBoxFlat.new()
	pp_s.bg_color = Color(0.12, 0.14, 0.18, 0.90)
	pp_s.set_corner_radius_all(6)
	pp_s.content_margin_left = 14
	pp_s.content_margin_right = 14
	pp_s.content_margin_top = 3
	pp_s.content_margin_bottom = 3
	pwr_pill.add_theme_stylebox_override("panel", pp_s)
	pwr_center.add_child(pwr_pill)

	_power_label = Label.new()
	_power_label.text = "Power 6"
	_power_label.add_theme_font_size_override("font_size", 16)
	_power_label.add_theme_color_override("font_color", Color.WHITE)
	pwr_pill.add_child(_power_label)

	var bar_row := HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_row.add_theme_constant_override("separation", 8)
	_power_panel.add_child(bar_row)

	var q_btn := Button.new()
	q_btn.text = "Q"
	q_btn.custom_minimum_size = Vector2(46, 46)
	var qe_s := StyleBoxFlat.new()
	qe_s.bg_color = Color(0.12, 0.14, 0.18, 0.94)
	qe_s.set_corner_radius_all(8)
	q_btn.add_theme_stylebox_override("normal", qe_s)
	q_btn.add_theme_font_size_override("font_size", 18)
	q_btn.add_theme_color_override("font_color", Color.WHITE)
	q_btn.pressed.connect(func(): _set_player_power(_player_power - 1))
	bar_row.add_child(q_btn)

	var seg_frame := PanelContainer.new()
	var sf_s := StyleBoxFlat.new()
	sf_s.bg_color = Color(0.10, 0.12, 0.16, 0.95)
	sf_s.set_corner_radius_all(8)
	sf_s.content_margin_left = 6
	sf_s.content_margin_right = 6
	sf_s.content_margin_top = 6
	sf_s.content_margin_bottom = 6
	seg_frame.add_theme_stylebox_override("panel", sf_s)
	bar_row.add_child(seg_frame)

	var seg_hbox := HBoxContainer.new()
	seg_hbox.add_theme_constant_override("separation", 5)
	seg_frame.add_child(seg_hbox)

	_power_segments.clear()
	for i in range(1, 11):
		var seg := Button.new()
		seg.custom_minimum_size = Vector2(36, 34)
		var seg_idx := i
		seg.pressed.connect(func(): _set_player_power(seg_idx))
		seg_hbox.add_child(seg)
		_power_segments.append(seg)

	var e_btn := Button.new()
	e_btn.text = "E"
	e_btn.custom_minimum_size = Vector2(46, 46)
	e_btn.add_theme_stylebox_override("normal", qe_s)
	e_btn.add_theme_font_size_override("font_size", 18)
	e_btn.add_theme_color_override("font_color", Color.WHITE)
	e_btn.pressed.connect(func(): _set_player_power(_player_power + 1))
	bar_row.add_child(e_btn)

	var ctrl_hint := Label.new()
	ctrl_hint.text = "Move Mouse to Aim Arrow  •  Q / E or Scroll to Set Power"
	ctrl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_hint.add_theme_font_size_override("font_size", 12)
	ctrl_hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	ctrl_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_power_panel.add_child(ctrl_hint)

	_refresh_power_bar()

	# ── Color Draft Panel (Pick Penguin Color Before Others Take It!) ─────────
	_build_color_draft_panel()

	# ── Victory / Eliminated Panel ───────────────────────────────────────────
	_build_end_panel()


func _build_color_draft_panel() -> void:
	_draft_panel = PanelContainer.new()
	_draft_panel.anchor_left = 0.5
	_draft_panel.anchor_top = 0.5
	_draft_panel.anchor_right = 0.5
	_draft_panel.anchor_bottom = 0.5
	_draft_panel.offset_left = -330.0
	_draft_panel.offset_top = -205.0
	_draft_panel.offset_right = 330.0
	_draft_panel.offset_bottom = 205.0

	var d_style := StyleBoxFlat.new()
	d_style.bg_color = Color(0.10, 0.14, 0.22, 0.95)
	d_style.set_corner_radius_all(16)
	d_style.border_width_left = 2
	d_style.border_width_top = 2
	d_style.border_width_right = 2
	d_style.border_width_bottom = 2
	d_style.border_color = Color(0.35, 0.82, 1.0, 0.9)
	d_style.content_margin_left = 22
	d_style.content_margin_right = 22
	d_style.content_margin_top = 18
	d_style.content_margin_bottom = 18
	_draft_panel.add_theme_stylebox_override("panel", d_style)
	_ui_layer.add_child(_draft_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_draft_panel.add_child(v)

	var title := Label.new()
	title.text = "🐧 PICK YOUR PENGUIN COLOR FAST!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(title)

	_draft_timer_label = Label.new()
	_draft_timer_label.text = "Other penguins are claiming colors — taken colors lock out! (10s)"
	_draft_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_draft_timer_label.add_theme_font_size_override("font_size", 13)
	_draft_timer_label.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	v.add_child(_draft_timer_label)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	_color_buttons.clear()
	for entry in PENGUIN_COLORS:
		var cid: String = entry["id"]
		var cname: String = entry["name"]
		var ccol: Color = entry["color"]

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142, 74)
		btn.text = cname
		btn.pressed.connect(func(): _on_player_pick_color(cid))
		grid.add_child(btn)
		_color_buttons[cid] = btn
		_style_color_button(cid, false, "")


func _style_color_button(cid: String, is_taken: bool, owner_name: String) -> void:
	if not _color_buttons.has(cid):
		return
	var btn: Button = _color_buttons[cid]
	var entry := _get_color_entry(cid)
	var base_col: Color = entry.get("color", Color.WHITE)
	var cname: String = entry.get("name", cid)

	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(10)
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2

	if is_taken:
		# Darker & disabled so it cannot be chosen a 2nd time!
		s.bg_color = base_col.darkened(0.68)
		s.bg_color.a = 0.85
		s.border_color = Color(0.25, 0.25, 0.28, 0.6)
		btn.disabled = true
		btn.text = "%s\n🔒 %s" % [cname, owner_name]
		btn.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
		btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.68, 0.72))
	else:
		s.bg_color = base_col
		s.border_color = Color.WHITE
		btn.disabled = false
		btn.text = cname
		var lum := base_col.get_luminance()
		btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1) if lum > 0.6 else Color.WHITE)

	var hover_s := s.duplicate() as StyleBoxFlat
	hover_s.bg_color = base_col.lightened(0.15) if not is_taken else s.bg_color

	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", hover_s)
	btn.add_theme_stylebox_override("disabled", s)


func _build_end_panel() -> void:
	_end_panel = PanelContainer.new()
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -240.0
	_end_panel.offset_top = -125.0
	_end_panel.offset_right = 240.0
	_end_panel.offset_bottom = 125.0
	_end_panel.visible = false

	var e_s := StyleBoxFlat.new()
	e_s.bg_color = Color(0.10, 0.14, 0.22, 0.96)
	e_s.set_corner_radius_all(16)
	e_s.border_width_left = 2
	e_s.border_width_top = 2
	e_s.border_width_right = 2
	e_s.border_width_bottom = 2
	e_s.border_color = Color(0.35, 0.82, 1.0)
	e_s.content_margin_left = 24
	e_s.content_margin_right = 24
	e_s.content_margin_top = 22
	e_s.content_margin_bottom = 22
	_end_panel.add_theme_stylebox_override("panel", e_s)
	_ui_layer.add_child(_end_panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_end_panel.add_child(v)

	_end_title_label = Label.new()
	_end_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title_label.add_theme_font_size_override("font_size", 28)
	_end_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	v.add_child(_end_title_label)

	_end_sub_label = Label.new()
	_end_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_sub_label.add_theme_font_size_override("font_size", 15)
	_end_sub_label.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_end_sub_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var again_btn := Button.new()
	again_btn.text = "🔄 Play Again"
	again_btn.custom_minimum_size = Vector2(150, 44)
	var ab_s := StyleBoxFlat.new()
	ab_s.bg_color = Color(0.15, 0.65, 0.95)
	ab_s.set_corner_radius_all(8)
	again_btn.add_theme_stylebox_override("normal", ab_s)
	again_btn.add_theme_color_override("font_color", Color.WHITE)
	again_btn.pressed.connect(func(): get_tree().reload_current_scene())
	row.add_child(again_btn)

	var lobby_btn := Button.new()
	lobby_btn.text = "← Back to Lobby"
	lobby_btn.custom_minimum_size = Vector2(150, 44)
	var lb_s := StyleBoxFlat.new()
	lb_s.bg_color = Color(0.24, 0.26, 0.32)
	lb_s.set_corner_radius_all(8)
	lobby_btn.add_theme_stylebox_override("normal", lb_s)
	lobby_btn.add_theme_color_override("font_color", Color.WHITE)
	lobby_btn.pressed.connect(func():
		_session_token += 1
		get_tree().change_scene_to_file("res://Lobby.tscn")
	)
	row.add_child(lobby_btn)


# ══════════════════════════════════════════════════════════════════════════════
#  PHASE 0: UNIQUE COLOR DRAFT
# ══════════════════════════════════════════════════════════════════════════════

func _start_color_draft() -> void:
	current_phase = Phase.DRAFT
	_taken_colors.clear()
	_player_chosen_color_id = ""
	_draft_timer = 10.0
	_bot_draft_timer = 0.70
	_bots_drafted = 0
	_draft_panel.visible = true
	_power_panel.visible = false
	_end_panel.visible = false

	for entry in PENGUIN_COLORS:
		_style_color_button(entry["id"], false, "")


func _process_draft(delta: float) -> void:
	_draft_timer -= delta
	_bot_draft_timer -= delta

	if _bot_draft_timer <= 0.0 and _bots_drafted < BOT_NAMES.size():
		_bot_draft_timer = randf_range(0.65, 1.15)
		_bot_claim_random_color(BOT_NAMES[_bots_drafted])
		_bots_drafted += 1

	_draft_timer_label.text = "Other penguins are claiming colors — taken colors turn dark! (%ds)" % max(ceili(_draft_timer), 0)

	if _draft_timer <= 0.0 and _player_chosen_color_id.is_empty():
		var available := _get_available_color_ids()
		if not available.is_empty():
			_on_player_pick_color(available[randi() % available.size()])


func _get_available_color_ids() -> Array[String]:
	var avail: Array[String] = []
	for entry in PENGUIN_COLORS:
		var cid: String = entry["id"]
		if not _taken_colors.has(cid):
			avail.append(cid)
	return avail


func _bot_claim_random_color(bot_name: String) -> String:
	var avail := _get_available_color_ids()
	if avail.is_empty():
		return ""
	var cid: String = avail[randi() % avail.size()]
	_taken_colors[cid] = bot_name
	_style_color_button(cid, true, bot_name)
	return cid


func _on_player_pick_color(cid: String) -> void:
	if current_phase != Phase.DRAFT:
		return
	if _taken_colors.has(cid):
		return

	_player_chosen_color_id = cid
	_taken_colors[cid] = "YOU"
	_style_color_button(cid, true, "YOU")

	# Remaining bots claim their unique colors immediately
	while _bots_drafted < BOT_NAMES.size():
		_bot_claim_random_color(BOT_NAMES[_bots_drafted])
		_bots_drafted += 1

	_draft_panel.visible = false
	_spawn_penguins_from_draft()
	_start_round()


func _get_color_entry(cid: String) -> Dictionary:
	for entry in PENGUIN_COLORS:
		if entry["id"] == cid:
			return entry
	return PENGUIN_COLORS[0]


func _spawn_penguins_from_draft() -> void:
	for p in _penguins:
		if is_instance_valid(p):
			p.queue_free()
	_penguins.clear()

	# Gather assignments
	var assignments: Array[Dictionary] = []
	var player_name_str: String = UserProfile.player_name if UserProfile else "You"
	assignments.append({
		"name": player_name_str,
		"color": _get_color_entry(_player_chosen_color_id).get("color", Color.CYAN),
		"is_player": true
	})

	for cid in _taken_colors.keys():
		var owner_str: String = _taken_colors[cid]
		if owner_str != "YOU":
			assignments.append({
				"name": owner_str,
				"color": _get_color_entry(cid).get("color", Color.BLACK),
				"is_player": false
			})

	var total := assignments.size()
	var spawn_r := arena_half_size * 0.62
	for i in total:
		var ang := (TAU / float(total)) * float(i)
		var p := KnockoutPenguin.new()
		add_child(p)
		p.global_position = Vector3(sin(ang) * spawn_r, 0.0, cos(ang) * spawn_r)
		p.setup(assignments[i]["name"], assignments[i]["color"], assignments[i]["is_player"])
		p.set_aim(ang, 6)
		_penguins.append(p)
		if p.is_player:
			_player_penguin = p


# ══════════════════════════════════════════════════════════════════════════════
#  ROUND FLOW (Aim -> Reveal Aims -> Launch Penguins -> Shrink Ice)
# ══════════════════════════════════════════════════════════════════════════════

func _start_round() -> void:
	_session_token += 1
	var token := _session_token
	current_round += 1
	current_phase = Phase.AIMING
	_phase_timer = 7.0

	_round_pill.text = "Round %d" % current_round
	_power_panel.visible = true
	_update_alive_badge()

	# Pick AI aims for bots
	for p in _penguins:
		if not is_instance_valid(p) or not p.is_alive:
			continue
		if p.is_player:
			p.set_arrow_visible(true)
			p.set_aim(_player_aim_angle, _player_power)
		else:
			p.set_arrow_visible(false)
			var bot_aim := _choose_bot_aim(p)
			p.set_aim(bot_aim["angle"], bot_aim["power"])

	while current_phase == Phase.AIMING and _phase_timer > 0.0:
		if token != _session_token:
			return
		_banner_title.text = "Revealing aims in %d" % max(ceili(_phase_timer), 1)
		await get_tree().create_timer(0.25).timeout
		_phase_timer -= 0.25

	if token != _session_token or current_phase != Phase.AIMING:
		return
	_start_reveal_phase(token)


func _process_aiming(delta: float) -> void:
	if not is_instance_valid(_player_penguin) or not _player_penguin.is_alive:
		return

	# Keyboard rotation option (A/D or Left/Right)
	var rot_dir := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		rot_dir += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		rot_dir -= 1.0

	if absf(rot_dir) > 0.01:
		_player_aim_angle += rot_dir * 2.4 * delta
	else:
		# Raycast mouse onto horizontal plane y = 0.0
		var mouse_pos := get_viewport().get_mouse_position()
		var ray_origin := _camera.project_ray_origin(mouse_pos)
		var ray_dir := _camera.project_ray_normal(mouse_pos)
		if absf(ray_dir.y) > 0.001:
			var t := -ray_origin.y / ray_dir.y
			if t > 0.0:
				var hit_pos := ray_origin + ray_dir * t
				var to_mouse := Vector3(hit_pos.x - _player_penguin.global_position.x, 0.0, hit_pos.z - _player_penguin.global_position.z)
				if to_mouse.length_squared() > 0.05:
					_player_aim_angle = atan2(-to_mouse.x, -to_mouse.z)

	_player_penguin.set_aim(_player_aim_angle, _player_power)


func _choose_bot_aim(bot: KnockoutPenguin) -> Dictionary:
	# If near edge, aim back inward; otherwise aim toward another alive penguin!
	var pos := bot.global_position
	var safe_limit := arena_half_size * 0.65
	if absf(pos.x) > safe_limit or absf(pos.z) > safe_limit:
		var inward := Vector3(-pos.x, 0.0, -pos.z).normalized()
		return {
			"angle": atan2(-inward.x, -inward.z) + randf_range(-0.35, 0.35),
			"power": randi_range(4, 7)
		}

	var candidates: Array[KnockoutPenguin] = []
	for other in _penguins:
		if other != bot and is_instance_valid(other) and other.is_alive:
			candidates.append(other)

	if not candidates.is_empty():
		var target := candidates[randi() % candidates.size()]
		var dir := (target.global_position - pos)
		dir.y = 0.0
		if dir.length_squared() > 0.05:
			return {
				"angle": atan2(-dir.x, -dir.z) + randf_range(-0.22, 0.22),
				"power": randi_range(5, 9)
			}

	return { "angle": randf_range(-PI, PI), "power": randi_range(4, 8) }


func _start_reveal_phase(token: int) -> void:
	current_phase = Phase.REVEALING
	_power_panel.visible = false
	_banner_title.text = "Revealing Aims!"

	for p in _penguins:
		if is_instance_valid(p) and p.is_alive:
			p.set_arrow_visible(true)

	await get_tree().create_timer(1.5).timeout
	if token != _session_token:
		return
	_start_launch_phase(token)


func _start_launch_phase(token: int) -> void:
	current_phase = Phase.LAUNCHING
	_banner_title.text = "Launching Penguins!"

	for p in _penguins:
		if is_instance_valid(p) and p.is_alive:
			p.launch()

	await get_tree().create_timer(3.2).timeout
	if token != _session_token:
		return

	for p in _penguins:
		if is_instance_valid(p):
			p.set_arrow_visible(false)

	_resolve_round(token)


func _process_launching(delta: float) -> void:
	for p in _penguins:
		if is_instance_valid(p):
			p.step_physics(delta, arena_half_size)

	_resolve_penguin_collisions()
	_update_alive_badge()


func _resolve_penguin_collisions() -> void:
	var n := _penguins.size()
	for i in range(n):
		var a := _penguins[i]
		if not is_instance_valid(a) or not a.is_alive:
			continue
		for j in range(i + 1, n):
			var b := _penguins[j]
			if not is_instance_valid(b) or not b.is_alive:
				continue

			var diff := b.global_position - a.global_position
			diff.y = 0.0
			var dist := diff.length()
			var min_dist := a.radius + b.radius
			if dist < min_dist:
				var normal := diff.normalized() if dist > 0.001 else Vector3(1.0, 0.0, 0.0)
				var overlap := min_dist - dist
				a.global_position -= normal * (overlap * 0.52)
				b.global_position += normal * (overlap * 0.52)

				# Elastic momentum transfer with knockback punch!
				var rel_vel := b.velocity_vec - a.velocity_vec
				rel_vel.y = 0.0
				var vel_along_normal := rel_vel.dot(normal)
				if vel_along_normal < 0.0:
					var restitution := 1.20
					var impulse := -(1.0 + restitution) * vel_along_normal * 0.5
					a.velocity_vec -= normal * impulse
					b.velocity_vec += normal * impulse


func _resolve_round(token: int) -> void:
	current_phase = Phase.RESOLUTION
	var alive_bots := 0
	var player_alive := is_instance_valid(_player_penguin) and _player_penguin.is_alive

	for p in _penguins:
		if is_instance_valid(p) and p.is_alive and not p.is_player:
			alive_bots += 1

	_update_alive_badge()

	if player_alive and alive_bots == 0:
		current_phase = Phase.GAME_OVER
		_banner_title.text = "KNOCKOUT CHAMPION!"
		if UserProfile:
			UserProfile.add_rewards(400, 200, true)
			_coins_badge.text = "🧊 %d Coins" % UserProfile.coins
		_end_title_label.text = "🏆 VICTORY ROYALE!"
		_end_sub_label.text = "You knocked every penguin off the ice!\n+400 Coins  •  +200 XP saved to your account."
		_end_panel.visible = true
		return

	if not player_alive:
		current_phase = Phase.GAME_OVER
		_banner_title.text = "KNOCKED OUT!"
		if UserProfile:
			UserProfile.add_rewards(60, 50, false)
			_coins_badge.text = "🧊 %d Coins" % UserProfile.coins
		_end_title_label.text = "❄️ KNOCKED OUT!"
		_end_sub_label.text = "You slid off the ice on Round %d!\n+60 Coins  •  +50 XP saved to your account." % current_round
		_end_panel.visible = true
		return

	# Shrink ice platform for next round
	_banner_title.text = "Ice Shrinking! (%d Left)" % (alive_bots + 1)
	var target_half := maxf(arena_half_size * 0.88, MIN_HALF_SIZE)
	var tween := create_tween()
	tween.tween_method(_apply_arena_size, arena_half_size, target_half, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.5).timeout
	if token != _session_token:
		return

	# Keep surviving penguins inside newly shrunk edge
	var safe_r := arena_half_size - 0.7
	for p in _penguins:
		if is_instance_valid(p) and p.is_alive:
			p.velocity_vec = Vector3.ZERO
			p.global_position.x = clampf(p.global_position.x, -safe_r, safe_r)
			p.global_position.z = clampf(p.global_position.z, -safe_r, safe_r)

	_start_round()


# ══════════════════════════════════════════════════════════════════════════════
#  POWER BAR & UI HELPERS
# ══════════════════════════════════════════════════════════════════════════════

func _set_player_power(new_pwr: int) -> void:
	_player_power = clampi(new_pwr, 1, 10)
	_refresh_power_bar()
	if is_instance_valid(_player_penguin):
		_player_penguin.set_aim(_player_aim_angle, _player_power)


func _refresh_power_bar() -> void:
	if is_instance_valid(_power_label):
		_power_label.text = "Power %d" % _player_power

	for i in _power_segments.size():
		var seg := _power_segments[i]
		var idx := i + 1
		var is_lit := idx <= _player_power
		var seg_col := Color(0.18, 0.20, 0.24)
		if is_lit:
			if idx <= 3:
				seg_col = Color(0.14, 0.85, 0.42) # Green
			elif idx <= 6:
				seg_col = Color(0.96, 0.84, 0.14) # Yellow
			elif idx <= 8:
				seg_col = Color(1.0, 0.54, 0.12)  # Orange
			else:
				seg_col = Color(0.96, 0.22, 0.22) # Red

		var s := StyleBoxFlat.new()
		s.bg_color = seg_col
		s.set_corner_radius_all(4)
		seg.add_theme_stylebox_override("normal", s)
		seg.add_theme_stylebox_override("hover", s)


func _update_alive_badge() -> void:
	if not is_instance_valid(_alive_badge):
		return
	var alive := 0
	for p in _penguins:
		if is_instance_valid(p) and p.is_alive:
			alive += 1
	_alive_badge.text = "Penguins Alive: %d" % alive
