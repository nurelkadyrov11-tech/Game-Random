extends Control

## Lobby.gd
## Main game lobby featuring:
## - Left side blocks: Profile, Store, My Skins
## - Right side blocks: Moneys, Friends, Modes, Play
## - Center: 3D Avatar Preview on neon podium

# ── Bottom-Center Rank / XP Card (from photo) ────────────────────────────────
var _rank_card_username: Label
var _rank_card_current_rank: Label
var _rank_card_next_rank: Label
var _rank_card_xp_label: Label
var _rank_card_xp_bar: ProgressBar

# ── Left Side: Profile, Store, My Skins ───────────────────────────────────────
var _profile_button: Button
var _profile_avatar_label: Label
var _profile_avatar_panel: PanelContainer
var _profile_name_label: Label
var _profile_level_label: Label
var _profile_xp_bar: ProgressBar
var _my_skins_sub_label: Label

# Profile Modal details
var _profile_modal: PanelContainer
var _profile_modal_name_label: Label
var _profile_modal_email_label: Label
var _profile_modal_stats_label: Label
var _profile_modal_xp_bar: ProgressBar

# Name Edit Dialog
var _name_edit_popup: PanelContainer
var _name_input_field: LineEdit

# ── Right Side: Moneys, Friends, Modes, Play ──────────────────────────────────
var _moneys_button: Button
var _coins_label: Label
var _gems_label: Label
var _moneys_gift_badge: Label

var _friends_button: Button
var _friends_badge: Label
var _team_status_label: Label

var _modes_button: Button
var _modes_current_label: Label
var _another_game_button: Button
var _play_button: Button

# ── Modals / Panels ───────────────────────────────────────────────────────────
var _modal_backdrop: ColorRect
var _moneys_modal: PanelContainer
var _store_modal: PanelContainer
var _my_skins_modal: PanelContainer
var _friends_modal: PanelContainer
var _modes_modal: PanelContainer
var _another_game_modal: PanelContainer

# Modal internal containers
var _moneys_balance_label: Label
var _daily_gifts_grid: GridContainer
var _daily_claim_button: Button
var _daily_status_label: Label

var _store_balance_label: Label
var _store_costumes_grid: GridContainer
var _store_guns_grid: GridContainer
var _store_tab_costumes_btn: Button
var _store_tab_guns_btn: Button

var _locker_costumes_grid: GridContainer
var _locker_guns_grid: GridContainer
var _locker_tab_costumes_btn: Button
var _locker_tab_guns_btn: Button

var _friends_invites_container: VBoxContainer
var _friends_list_container: VBoxContainer
var _team_info_container: VBoxContainer
var _leave_team_btn: Button

var _modes_list_container: VBoxContainer

# Toast notification
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# 3D Avatar Preview Reference
var _avatar_preview: LobbyAvatarPreview


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if GameManager:
		GameManager.stop_match()

	_build_3d_viewport_background()
	_build_ui()
	_update_profile_ui()

	# Connect UserProfile signals
	if UserProfile:
		UserProfile.profile_updated.connect(_update_profile_ui)
		UserProfile.currency_updated.connect(func(_c, _g): _update_profile_ui())
		UserProfile.team_updated.connect(func(_t, _in_t): _update_profile_ui())
		UserProfile.mode_selected.connect(func(_m): _update_profile_ui())

	# Initial toast welcome
	_show_toast("Welcome back, %s!" % UserProfile.player_name)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(_toast_panel):
			_toast_panel.visible = false


# ══════════════════════════════════════════════════════════════════════════════
#  3D AVATAR BACKGROUND VIEWPORT
# ══════════════════════════════════════════════════════════════════════════════

func _build_3d_viewport_background() -> void:
	# SubViewportContainer filling the screen behind UI
	var vp_container := SubViewportContainer.new()
	vp_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp_container.stretch = true
	add_child(vp_container)

	var sub_vp := SubViewport.new()
	sub_vp.handle_input_locally = false
	sub_vp.size = get_viewport_rect().size
	vp_container.add_child(sub_vp)

	var world_3d := Node3D.new()
	sub_vp.add_child(world_3d)

	# Bunker Camera (framed just like the armory photo)
	var cam := Camera3D.new()
	cam.current = true
	cam.fov = 58.0
	world_3d.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.38, 2.55), Vector3(0.0, 1.15, -0.6), Vector3.UP)

	# Warm Bunker Lighting
	var ceiling_light := OmniLight3D.new()
	ceiling_light.position = Vector3(0.0, 3.1, 0.3)
	ceiling_light.light_color = Color(1.0, 0.92, 0.80)
	ceiling_light.light_energy = 3.2
	ceiling_light.omni_range = 10.0
	ceiling_light.shadow_enabled = true
	world_3d.add_child(ceiling_light)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 18.0, 0.0)
	key_light.light_color = Color(1.0, 0.95, 0.86)
	key_light.light_energy = 1.05
	world_3d.add_child(key_light)

	# World Environment
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.10, 0.09, 0.07)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.32, 0.28, 0.23)
	env.environment = environment
	world_3d.add_child(env)

	# Build Wooden Armory Bunker Room
	_build_armory_room(world_3d)

	# 3D Avatar Preview standing on the bunker rug
	_avatar_preview = LobbyAvatarPreview.new()
	_avatar_preview.position = Vector3(0.0, 0.0, 0.0)
	world_3d.add_child(_avatar_preview)


func _build_armory_room(parent: Node3D) -> void:
	var room := Node3D.new()
	room.name = "ArmoryRoom"
	parent.add_child(room)

	# 1. Carpeted Bunker Floor
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	floor_box.size = Vector3(7.0, 0.1, 6.5)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.24, 0.23, 0.16)
	floor_mat.roughness = 0.95
	floor_box.material = floor_mat
	floor_mesh.mesh = floor_box
	floor_mesh.position = Vector3(0.0, -0.05, 0.4)
	room.add_child(floor_mesh)

	# 2. Ceiling
	var ceil_mesh := MeshInstance3D.new()
	var ceil_box := BoxMesh.new()
	ceil_box.size = Vector3(7.0, 0.1, 6.5)
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.30, 0.25, 0.19)
	ceil_mat.roughness = 0.9
	ceil_box.material = ceil_mat
	ceil_mesh.mesh = ceil_box
	ceil_mesh.position = Vector3(0.0, 3.65, 0.4)
	room.add_child(ceil_mesh)

	# 3. Horizontal Wood Plank Walls (Back, Left, Right)
	var wood_a := StandardMaterial3D.new()
	wood_a.albedo_color = Color(0.50, 0.43, 0.32)
	wood_a.roughness = 0.85

	var wood_b := StandardMaterial3D.new()
	wood_b.albedo_color = Color(0.45, 0.38, 0.28)
	wood_b.roughness = 0.85

	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.18, 0.14, 0.10)
	seam_mat.roughness = 0.9

	var plank_rows: int = 11
	var plank_h: float = 0.33
	for i in plank_rows:
		var y_pos: float = plank_h * 0.5 + i * plank_h
		var w_mat := wood_a if (i % 2 == 0) else wood_b

		# Back wall plank
		var back_p := MeshInstance3D.new()
		var back_box := BoxMesh.new()
		back_box.size = Vector3(6.4, plank_h - 0.015, 0.12)
		back_box.material = w_mat
		back_p.mesh = back_box
		back_p.position = Vector3(0.0, y_pos, -2.15)
		room.add_child(back_p)

		# Left wall plank
		var left_p := MeshInstance3D.new()
		var side_box := BoxMesh.new()
		side_box.size = Vector3(0.12, plank_h - 0.015, 5.8)
		side_box.material = w_mat
		left_p.mesh = side_box
		left_p.position = Vector3(-3.05, y_pos, 0.65)
		room.add_child(left_p)

		# Right wall plank
		var right_p := MeshInstance3D.new()
		right_p.mesh = side_box
		right_p.position = Vector3(3.05, y_pos, 0.65)
		room.add_child(right_p)

		# Dark seam strip behind wall joints
		var seam := MeshInstance3D.new()
		var seam_box := BoxMesh.new()
		seam_box.size = Vector3(6.3, 0.02, 0.02)
		seam_box.material = seam_mat
		seam.mesh = seam_box
		seam.position = Vector3(0.0, y_pos + plank_h * 0.48, -2.085)
		room.add_child(seam)

	# 4. Back Wooden Bench / Step
	var bench := MeshInstance3D.new()
	var bench_box := BoxMesh.new()
	bench_box.size = Vector3(6.0, 0.42, 0.72)
	bench_box.material = wood_a
	bench.mesh = bench_box
	bench.position = Vector3(0.0, 0.21, -1.75)
	room.add_child(bench)

	# 5. Mounted 3D Gun Rack on the Back Wood Wall (Pistols, SMGs, Rifles)
	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Color(0.11, 0.12, 0.14)
	metal_dark.metallic = 0.75
	metal_dark.roughness = 0.35

	var wood_stock := StandardMaterial3D.new()
	wood_stock.albedo_color = Color(0.42, 0.20, 0.10)
	wood_stock.roughness = 0.55

	# Top row: 2 pistols
	_add_wall_gun(room, Vector3(-0.95, 2.55, -2.04), 0.28, 0.07, false, metal_dark, wood_stock)
	_add_wall_gun(room, Vector3(0.75, 2.58, -2.04), 0.28, 0.07, false, metal_dark, wood_stock)

	# Middle row: 3 SMGs / compact carbines
	_add_wall_gun(room, Vector3(-1.05, 2.02, -2.04), 0.34, 0.08, false, metal_dark, wood_stock)
	_add_wall_gun(room, Vector3(-0.12, 2.08, -2.04), 0.42, 0.09, false, metal_dark, wood_stock)
	_add_wall_gun(room, Vector3(0.85, 2.04, -2.04), 0.52, 0.08, false, metal_dark, wood_stock)

	# Lower row: AK-style rifle (left) and M4-style rifle (right)
	_add_wall_gun(room, Vector3(-0.95, 1.48, -2.04), 0.92, 0.09, true, metal_dark, wood_stock)
	_add_wall_gun(room, Vector3(0.85, 1.48, -2.04), 0.95, 0.09, false, metal_dark, wood_stock)

	# 6. Tipped Red Soda Can & Puddle on Back-Left Bench (like photo)
	var can_mesh := MeshInstance3D.new()
	var can_cyl := CylinderMesh.new()
	can_cyl.top_radius = 0.085
	can_cyl.bottom_radius = 0.085
	can_cyl.height = 0.26
	var can_mat := StandardMaterial3D.new()
	can_mat.albedo_color = Color(0.82, 0.08, 0.08)
	can_mat.metallic = 0.5
	can_mat.roughness = 0.3
	can_cyl.material = can_mat
	can_mesh.mesh = can_cyl
	can_mesh.position = Vector3(-1.32, 0.50, -1.56)
	can_mesh.rotation_degrees = Vector3(82.0, 28.0, 14.0)
	room.add_child(can_mesh)

	var spill := MeshInstance3D.new()
	var spill_cyl := CylinderMesh.new()
	spill_cyl.top_radius = 0.22
	spill_cyl.bottom_radius = 0.22
	spill_cyl.height = 0.01
	var spill_mat := StandardMaterial3D.new()
	spill_mat.albedo_color = Color(0.05, 0.05, 0.06)
	spill_mat.roughness = 0.2
	spill_cyl.material = spill_mat
	spill.mesh = spill_cyl
	spill.position = Vector3(-1.42, 0.425, -1.52)
	room.add_child(spill)

	# 7. Red Puddle on Right Floor (like photo)
	var red_puddle := MeshInstance3D.new()
	var puddle_cyl := CylinderMesh.new()
	puddle_cyl.top_radius = 0.34
	puddle_cyl.bottom_radius = 0.34
	puddle_cyl.height = 0.01
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.68, 0.04, 0.04)
	puddle_mat.roughness = 0.25
	puddle_cyl.material = puddle_mat
	red_puddle.mesh = puddle_cyl
	red_puddle.scale = Vector3(1.25, 1.0, 0.85)
	red_puddle.position = Vector3(1.45, 0.008, -0.75)
	room.add_child(red_puddle)


func _add_wall_gun(room: Node3D, pos: Vector3, length: float, thickness: float, has_wood_stock: bool, metal_mat: Material, wood_mat: Material) -> void:
	var g := Node3D.new()
	g.position = pos
	room.add_child(g)

	# Receiver / Barrel
	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(length, thickness, 0.05)
	body_box.material = metal_mat
	body.mesh = body_box
	g.add_child(body)

	# Grip
	var grip := MeshInstance3D.new()
	var grip_box := BoxMesh.new()
	grip_box.size = Vector3(0.055, 0.14, 0.04)
	grip_box.material = wood_mat if has_wood_stock else metal_mat
	grip.mesh = grip_box
	grip.position = Vector3(-length * 0.12, -0.09, 0.0)
	grip.rotation_degrees = Vector3(0.0, 0.0, -14.0)
	g.add_child(grip)

	# Magazine (if rifle/SMG)
	if length >= 0.38:
		var mag := MeshInstance3D.new()
		var mag_box := BoxMesh.new()
		mag_box.size = Vector3(0.055, 0.18, 0.04)
		mag_box.material = metal_mat
		mag.mesh = mag_box
		mag.position = Vector3(length * 0.06, -0.11, 0.0)
		mag.rotation_degrees = Vector3(0.0, 0.0, 12.0)
		g.add_child(mag)

	# Stock (if rifle)
	if length >= 0.65:
		var stock := MeshInstance3D.new()
		var stock_box := BoxMesh.new()
		stock_box.size = Vector3(length * 0.28, thickness * 1.1, 0.045)
		stock_box.material = wood_mat if has_wood_stock else metal_mat
		stock.mesh = stock_box
		stock.position = Vector3(-length * 0.42, -0.02, 0.0)
		g.add_child(stock)


# ══════════════════════════════════════════════════════════════════════════════
#  2D LOBBY UI CONSTRUCTION
# ══════════════════════════════════════════════════════════════════════════════

func _build_ui() -> void:
	# ── LEFT-SIDE BLOCKS: Profile, Store, My Skins (Pill buttons like photo) ──
	_build_left_side_menu()

	# ── RIGHT-SIDE BLOCKS: Moneys, Friends, Modes, Play ───────────────────────
	_build_right_side_controls()

	# ── BOTTOM-CENTER: Username / Current Rank / Next Rank / XP Card ──────────
	_build_bottom_rank_card()

	# ── MODAL POPUPS ──────────────────────────────────────────────────────────
	_build_modal_layer()

	# ── TOAST NOTIFICATION ───────────────────────────────────────────────────
	_build_toast_notification()


func _apply_pill_style(btn: Button, bg_col: Color = Color(0.20, 0.21, 0.23, 0.90), radius: int = 28) -> void:
	var norm := StyleBoxFlat.new()
	norm.bg_color = bg_col
	norm.set_corner_radius_all(radius)
	norm.shadow_color = Color(0, 0, 0, 0.35)
	norm.shadow_size = 6
	norm.content_margin_left = 18
	norm.content_margin_right = 18
	norm.content_margin_top = 8
	norm.content_margin_bottom = 8

	var hover := norm.duplicate() as StyleBoxFlat
	hover.bg_color = bg_col.lightened(0.14)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)


# ══════════════════════════════════════════════════════════════════════════════
#  1. LEFT-SIDE BLOCKS (Profile, Store, My Skins)
# ══════════════════════════════════════════════════════════════════════════════

func _build_left_side_menu() -> void:
	var left_vbox := VBoxContainer.new()
	left_vbox.anchor_left = 0.0
	left_vbox.anchor_top = 0.0
	left_vbox.offset_left = 26.0
	left_vbox.offset_top = 34.0
	left_vbox.custom_minimum_size = Vector2(310, 0)
	left_vbox.add_theme_constant_override("separation", 12)
	add_child(left_vbox)

	# ── 1. PROFILE BLOCK ─────────────────────────────────────────────────────
	_profile_button = _create_pill_button("👤", "PROFILE", "", 310, 56)
	_profile_button.pressed.connect(_open_profile_modal)
	left_vbox.add_child(_profile_button)
	_profile_name_label = _profile_button.get_meta("sub_label") as Label

	# ── 2. STORE BLOCK ───────────────────────────────────────────────────────
	var store_btn := _create_pill_button("🛒", "STORE", "", 310, 56)
	store_btn.pressed.connect(_open_store_modal)
	left_vbox.add_child(store_btn)

	# ── 3. MY SKINS BLOCK ────────────────────────────────────────────────────
	var my_skins_btn := _create_pill_button("🔫", "MY SKINS", "", 310, 56)
	my_skins_btn.pressed.connect(_open_my_skins_modal)
	left_vbox.add_child(my_skins_btn)
	_my_skins_sub_label = my_skins_btn.get_meta("sub_label") as Label


func _create_pill_button(icon_text: String, title: String, subtitle: String = "", width: float = 310.0, height: float = 56.0, bg_col: Color = Color(0.20, 0.21, 0.23, 0.90)) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(width, height)
	_apply_pill_style(btn, bg_col, int(height * 0.5))

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	btn.add_child(hbox)

	var icon_lbl := Label.new()
	icon_lbl.text = icon_text
	icon_lbl.custom_minimum_size = Vector2(36, 0)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 22)
	icon_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.88))
	hbox.add_child(icon_lbl)

	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.alignment = BoxContainer.ALIGNMENT_CENTER
	text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_v.add_theme_constant_override("separation", 0)
	hbox.add_child(text_v)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	text_v.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle
	sub_lbl.visible = not subtitle.is_empty()
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	text_v.add_child(sub_lbl)

	var right_spacer := Control.new()
	right_spacer.custom_minimum_size = Vector2(36, 0)
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_spacer)

	btn.set_meta("title_label", title_lbl)
	btn.set_meta("sub_label", sub_lbl)
	return btn


# ══════════════════════════════════════════════════════════════════════════════
#  2. RIGHT-SIDE BLOCKS (Moneys, Friends, Modes, Play)
# ══════════════════════════════════════════════════════════════════════════════

func _build_right_side_controls() -> void:
	# ── TOP-RIGHT: MONEYS BLOCK (Dark Pill Style) ────────────────────────────
	_moneys_button = Button.new()
	_moneys_button.anchor_left = 1.0
	_moneys_button.anchor_top = 0.0
	_moneys_button.anchor_right = 1.0
	_moneys_button.anchor_bottom = 0.0
	_moneys_button.offset_left = -334.0
	_moneys_button.offset_top = 34.0
	_moneys_button.offset_right = -24.0
	_moneys_button.offset_bottom = 104.0
	_apply_pill_style(_moneys_button, Color(0.20, 0.21, 0.23, 0.90), 32)
	_moneys_button.pressed.connect(_open_moneys_modal)
	add_child(_moneys_button)

	var m_vbox := VBoxContainer.new()
	m_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	m_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_vbox.add_theme_constant_override("separation", 2)
	_moneys_button.add_child(m_vbox)

	var m_top_row := HBoxContainer.new()
	m_top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	m_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_top_row.add_theme_constant_override("separation", 8)
	m_vbox.add_child(m_top_row)

	var m_title := Label.new()
	m_title.text = "💰 MONEYS"
	m_title.add_theme_font_size_override("font_size", 14)
	m_title.add_theme_color_override("font_color", Color.WHITE)
	m_top_row.add_child(m_title)

	_moneys_gift_badge = Label.new()
	_moneys_gift_badge.text = "• Gift Ready"
	_moneys_gift_badge.add_theme_font_size_override("font_size", 11)
	_moneys_gift_badge.add_theme_color_override("font_color", Color(0.95, 0.85, 0.25))
	m_top_row.add_child(_moneys_gift_badge)

	var m_bal_row := HBoxContainer.new()
	m_bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	m_bal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_bal_row.add_theme_constant_override("separation", 18)
	m_vbox.add_child(m_bal_row)

	_coins_label = Label.new()
	_coins_label.text = "%d 🪙" % UserProfile.coins
	_coins_label.add_theme_font_size_override("font_size", 19)
	_coins_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.35))
	m_bal_row.add_child(_coins_label)

	_gems_label = Label.new()
	_gems_label.text = "%d 💎" % UserProfile.gems
	_gems_label.add_theme_font_size_override("font_size", 19)
	_gems_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.95))
	m_bal_row.add_child(_gems_label)

	# ── BOTTOM-RIGHT STACK: Another Game, Friends, Modes, Play ───────────────
	var br_vbox := VBoxContainer.new()
	br_vbox.anchor_left = 1.0
	br_vbox.anchor_top = 1.0
	br_vbox.anchor_right = 1.0
	br_vbox.anchor_bottom = 1.0
	br_vbox.offset_left = -334.0
	br_vbox.offset_top = -302.0
	br_vbox.offset_right = -24.0
	br_vbox.offset_bottom = -24.0
	br_vbox.add_theme_constant_override("separation", 10)
	add_child(br_vbox)

	# ── ANOTHER GAME BLOCK ───────────────────────────────────────────────────
	_another_game_button = _create_pill_button("🐧", "ANOTHER GAME", "Knockout! Penguin Arena", 310, 56)
	_another_game_button.pressed.connect(_open_another_game_modal)
	br_vbox.add_child(_another_game_button)

	# ── FRIENDS BLOCK ────────────────────────────────────────────────────────
	_friends_button = _create_pill_button("👥", "FRIENDS", "(1 Invite!)", 310, 56)
	_friends_button.pressed.connect(_open_friends_modal)
	br_vbox.add_child(_friends_button)
	_friends_badge = _friends_button.get_meta("sub_label") as Label

	# ── MODES BLOCK ──────────────────────────────────────────────────────────
	_modes_button = _create_pill_button("⚙️", "MODES", "Classic Arena • 10s Aim", 310, 58)
	_modes_button.pressed.connect(_open_modes_modal)
	br_vbox.add_child(_modes_button)
	_modes_current_label = _modes_button.get_meta("sub_label") as Label

	# ── PLAY BLOCK ───────────────────────────────────────────────────────────
	_play_button = _create_pill_button("▶", "PLAY", "CLASSIC ARENA • SOLO", 310, 68, Color(0.24, 0.25, 0.28, 0.95))
	_play_button.pressed.connect(_on_play_button_pressed)
	br_vbox.add_child(_play_button)


# ══════════════════════════════════════════════════════════════════════════════
#  3. BOTTOM-CENTER RANK & XP CARD (Matching Photo)
# ══════════════════════════════════════════════════════════════════════════════

func _build_bottom_rank_card() -> void:
	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_top = 1.0
	card.anchor_right = 0.5
	card.anchor_bottom = 1.0
	card.offset_left = -225.0
	card.offset_top = -148.0
	card.offset_right = 225.0
	card.offset_bottom = -18.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.19, 0.21, 0.92)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", style)
	add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Row 1: Username (left) & Next Rank (right)
	var row1 := HBoxContainer.new()
	vbox.add_child(row1)

	var user_col := VBoxContainer.new()
	user_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	user_col.add_theme_constant_override("separation", 0)
	row1.add_child(user_col)

	var user_hdr := Label.new()
	user_hdr.text = "Username"
	user_hdr.add_theme_font_size_override("font_size", 18)
	user_hdr.add_theme_color_override("font_color", Color.WHITE)
	user_col.add_child(user_hdr)

	_rank_card_username = Label.new()
	_rank_card_username.text = UserProfile.player_name
	_rank_card_username.add_theme_font_size_override("font_size", 15)
	_rank_card_username.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	user_col.add_child(_rank_card_username)

	var next_col := VBoxContainer.new()
	next_col.add_theme_constant_override("separation", 0)
	row1.add_child(next_col)

	var next_hdr := Label.new()
	next_hdr.text = "Next Rank"
	next_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_hdr.add_theme_font_size_override("font_size", 18)
	next_hdr.add_theme_color_override("font_color", Color.WHITE)
	next_col.add_child(next_hdr)

	_rank_card_next_rank = Label.new()
	_rank_card_next_rank.text = str(UserProfile.level + 1)
	_rank_card_next_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_card_next_rank.add_theme_font_size_override("font_size", 16)
	_rank_card_next_rank.add_theme_color_override("font_color", Color(0.95, 0.85, 0.25))
	next_col.add_child(_rank_card_next_rank)

	# Row 2: Current Rank (left) & XP (right)
	var row2 := HBoxContainer.new()
	vbox.add_child(row2)

	var curr_col := VBoxContainer.new()
	curr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curr_col.add_theme_constant_override("separation", 0)
	row2.add_child(curr_col)

	var curr_hdr := Label.new()
	curr_hdr.text = "Current Rank"
	curr_hdr.add_theme_font_size_override("font_size", 17)
	curr_hdr.add_theme_color_override("font_color", Color.WHITE)
	curr_col.add_child(curr_hdr)

	_rank_card_current_rank = Label.new()
	_rank_card_current_rank.text = str(UserProfile.level)
	_rank_card_current_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_card_current_rank.custom_minimum_size = Vector2(95, 0)
	_rank_card_current_rank.add_theme_font_size_override("font_size", 16)
	_rank_card_current_rank.add_theme_color_override("font_color", Color(0.95, 0.85, 0.25))
	curr_col.add_child(_rank_card_current_rank)

	var xp_col := VBoxContainer.new()
	xp_col.add_theme_constant_override("separation", 0)
	row2.add_child(xp_col)

	var xp_hdr := Label.new()
	xp_hdr.text = "XP"
	xp_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_hdr.add_theme_font_size_override("font_size", 17)
	xp_hdr.add_theme_color_override("font_color", Color.WHITE)
	xp_col.add_child(xp_hdr)

	_rank_card_xp_label = Label.new()
	_rank_card_xp_label.text = "%d/%d" % [UserProfile.xp, UserProfile.xp_max]
	_rank_card_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_card_xp_label.add_theme_font_size_override("font_size", 17)
	_rank_card_xp_label.add_theme_color_override("font_color", Color.WHITE)
	xp_col.add_child(_rank_card_xp_label)

	# Row 3: Black & White XP Progress Bar (matching photo)
	_rank_card_xp_bar = ProgressBar.new()
	_rank_card_xp_bar.custom_minimum_size = Vector2(0, 14)
	_rank_card_xp_bar.max_value = UserProfile.xp_max
	_rank_card_xp_bar.value = UserProfile.xp
	_rank_card_xp_bar.show_percentage = false

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.03, 0.03, 0.03, 1.0)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	_rank_card_xp_bar.add_theme_stylebox_override("background", bar_bg)
	_rank_card_xp_bar.add_theme_stylebox_override("fill", bar_fill)
	vbox.add_child(_rank_card_xp_bar)


# ══════════════════════════════════════════════════════════════════════════════
#  MODAL POPUPS & CONTAINERS
# ══════════════════════════════════════════════════════════════════════════════

func _build_modal_layer() -> void:
	# Semi-transparent backdrop
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.0, 0.0, 0.0, 0.72)
	_modal_backdrop.visible = false
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close_all_modals()
	)
	add_child(_modal_backdrop)

	_build_profile_modal()
	_build_moneys_modal()
	_build_store_modal()
	_build_my_skins_modal()
	_build_friends_modal()
	_build_modes_modal()
	_build_another_game_modal()
	_build_name_edit_popup()


func _create_modal_panel(title: String, width: float, height: float) -> Dictionary:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -width / 2.0
	panel.offset_top = -height / 2.0
	panel.offset_right = width / 2.0
	panel.offset_bottom = height / 2.0
	panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.19, 0.98)
	style.set_corner_radius_all(14)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.25, 0.35, 0.52, 0.9)
	style.shadow_color = Color(0, 0, 0, 0.75)
	style.shadow_size = 24
	style.content_margin_left = 22
	style.content_margin_top = 18
	style.content_margin_right = 22
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	# Header (Title + Close Button)
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.2, 0.25, 0.35, 0.6)
	close_style.set_corner_radius_all(16)
	close_btn.add_theme_stylebox_override("normal", close_style)
	close_btn.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	close_btn.pressed.connect(_close_all_modals)
	header.add_child(close_btn)

	var sep := HSeparator.new()
	var sep_s := StyleBoxLine.new()
	sep_s.color = Color(0.25, 0.32, 0.45, 0.5)
	sep.add_theme_stylebox_override("separator", sep_s)
	vbox.add_child(sep)

	return { "panel": panel, "content": vbox }


# ══════════════════════════════════════════════════════════════════════════════
#  A. PROFILE MODAL
# ══════════════════════════════════════════════════════════════════════════════

func _build_profile_modal() -> void:
	var res := _create_modal_panel("👤 PLAYER PROFILE", 500, 380)
	_profile_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	_profile_modal_name_label = Label.new()
	_profile_modal_name_label.add_theme_font_size_override("font_size", 22)
	_profile_modal_name_label.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(_profile_modal_name_label)

	_profile_modal_email_label = Label.new()
	_profile_modal_email_label.add_theme_font_size_override("font_size", 13)
	_profile_modal_email_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.85))
	content.add_child(_profile_modal_email_label)

	_profile_modal_stats_label = Label.new()
	_profile_modal_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_profile_modal_stats_label.add_theme_font_size_override("font_size", 14)
	_profile_modal_stats_label.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	content.add_child(_profile_modal_stats_label)

	_profile_modal_xp_bar = ProgressBar.new()
	_profile_modal_xp_bar.custom_minimum_size = Vector2(0, 16)
	_profile_modal_xp_bar.max_value = UserProfile.xp_max
	_profile_modal_xp_bar.value = UserProfile.xp
	content.add_child(_profile_modal_xp_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	content.add_child(btn_row)

	var edit_name_btn := Button.new()
	edit_name_btn.text = "✎ Change Name"
	edit_name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_name_btn.custom_minimum_size = Vector2(0, 42)
	var e_style := StyleBoxFlat.new()
	e_style.bg_color = Color(0.12, 0.52, 0.92)
	e_style.set_corner_radius_all(8)
	edit_name_btn.add_theme_stylebox_override("normal", e_style)
	edit_name_btn.add_theme_color_override("font_color", Color.WHITE)
	edit_name_btn.pressed.connect(_open_name_edit_popup)
	btn_row.add_child(edit_name_btn)

	var switch_btn := Button.new()
	switch_btn.text = "⇄ Switch Google Account"
	switch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switch_btn.custom_minimum_size = Vector2(0, 42)
	var s_style := StyleBoxFlat.new()
	s_style.bg_color = Color(0.20, 0.24, 0.34)
	s_style.set_corner_radius_all(8)
	switch_btn.add_theme_stylebox_override("normal", s_style)
	switch_btn.add_theme_color_override("font_color", Color.WHITE)
	switch_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://LoginScreen.tscn"))
	btn_row.add_child(switch_btn)


func _refresh_profile_modal() -> void:
	if not UserProfile:
		return
	var costume_name: String = UserProfile.get_active_costume_data().get("name", "Classic")
	var gun_name: String = UserProfile.get_active_gun_skin_data().get("name", "Standard")
	var email_text: String = UserProfile.google_email if not UserProfile.google_email.is_empty() else "Guest Account (Not linked)"

	_profile_modal_name_label.text = "%s  (LVL %d)" % [UserProfile.player_name, UserProfile.level]
	_profile_modal_email_label.text = "Account: %s" % email_text
	_profile_modal_stats_label.text = "XP: %d / %d  •  Matches: %d  •  Wins: %d\nEquipped Skin: %s  •  Gun: %s" % [
		UserProfile.xp,
		UserProfile.xp_max,
		UserProfile.matches_played,
		UserProfile.matches_won,
		costume_name,
		gun_name
	]
	_profile_modal_xp_bar.max_value = UserProfile.xp_max
	_profile_modal_xp_bar.value = UserProfile.xp


# ══════════════════════════════════════════════════════════════════════════════
#  B. MONEYS & DAILY GIFTS MODAL
# ══════════════════════════════════════════════════════════════════════════════

func _build_moneys_modal() -> void:
	var res := _create_modal_panel("💰 MONEYS & DAILY REWARDS", 680, 470)
	_moneys_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	_moneys_balance_label = Label.new()
	_moneys_balance_label.text = "Coins: %d 🪙   •   Gems: %d 💎" % [UserProfile.coins, UserProfile.gems]
	_moneys_balance_label.add_theme_font_size_override("font_size", 20)
	_moneys_balance_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	content.add_child(_moneys_balance_label)

	_daily_status_label = Label.new()
	_daily_status_label.text = "Claim your 7-day daily reward to earn free Coins & Skins, or play matches to win more!"
	_daily_status_label.add_theme_font_size_override("font_size", 13)
	_daily_status_label.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	content.add_child(_daily_status_label)

	_daily_gifts_grid = GridContainer.new()
	_daily_gifts_grid.columns = 7
	_daily_gifts_grid.add_theme_constant_override("h_separation", 8)
	_daily_gifts_grid.add_theme_constant_override("v_separation", 8)
	content.add_child(_daily_gifts_grid)

	_daily_claim_button = Button.new()
	_daily_claim_button.text = "🎁 CLAIM TODAY'S REWARD"
	_daily_claim_button.custom_minimum_size = Vector2(0, 48)
	var claim_s := StyleBoxFlat.new()
	claim_s.bg_color = Color(0.12, 0.72, 0.35)
	claim_s.set_corner_radius_all(10)
	_daily_claim_button.add_theme_stylebox_override("normal", claim_s)
	_daily_claim_button.add_theme_font_size_override("font_size", 16)
	_daily_claim_button.add_theme_color_override("font_color", Color.WHITE)
	_daily_claim_button.pressed.connect(_on_claim_daily_gift)
	content.add_child(_daily_claim_button)


func _refresh_moneys_modal() -> void:
	if is_instance_valid(_moneys_balance_label):
		_moneys_balance_label.text = "Coins: %d 🪙   •   Gems: %d 💎" % [UserProfile.coins, UserProfile.gems]
	_refresh_daily_gifts_grid()


func _refresh_daily_gifts_grid() -> void:
	for child in _daily_gifts_grid.get_children():
		child.queue_free()

	for gift in UserProfile.DAILY_GIFTS:
		var day_num: int = gift.get("day", 1)
		var is_past: bool = day_num < UserProfile.daily_claim_day
		var is_current: bool = day_num == UserProfile.daily_claim_day

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(85, 130)

		var c_style := StyleBoxFlat.new()
		if is_current:
			c_style.bg_color = Color(0.2, 0.28, 0.42, 0.95)
			c_style.border_color = Color(1.0, 0.85, 0.2)
			c_style.border_width_left = 2
			c_style.border_width_top = 2
			c_style.border_width_right = 2
			c_style.border_width_bottom = 2
		elif is_past:
			c_style.bg_color = Color(0.12, 0.15, 0.20, 0.6)
			c_style.border_color = Color(0.25, 0.3, 0.4, 0.4)
			c_style.border_width_left = 1
			c_style.border_width_top = 1
			c_style.border_width_right = 1
			c_style.border_width_bottom = 1
		else:
			c_style.bg_color = Color(0.14, 0.18, 0.25, 0.8)
			c_style.border_color = Color(0.25, 0.35, 0.5, 0.6)
			c_style.border_width_left = 1
			c_style.border_width_top = 1
			c_style.border_width_right = 1
			c_style.border_width_bottom = 1

		c_style.set_corner_radius_all(8)
		c_style.content_margin_left = 6
		c_style.content_margin_top = 8
		c_style.content_margin_right = 6
		c_style.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", c_style)
		_daily_gifts_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var day_lbl := Label.new()
		day_lbl.text = "DAY %d" % day_num
		day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		day_lbl.add_theme_font_size_override("font_size", 12)
		day_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2) if is_current else Color(0.7, 0.75, 0.85))
		cv.add_child(day_lbl)

		var icon_lbl := Label.new()
		match gift.get("reward_type"):
			"coins": icon_lbl.text = "🪙"
			"costume": icon_lbl.text = "👕"
			"gun_skin": icon_lbl.text = "🔫"
			"grand_prize": icon_lbl.text = "👑"
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 26)
		cv.add_child(icon_lbl)

		var name_lbl := Label.new()
		name_lbl.text = gift.get("label", "")
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override("font_size", 10)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		cv.add_child(name_lbl)

		var state_lbl := Label.new()
		if is_past:
			state_lbl.text = "✓ Claimed"
			state_lbl.add_theme_color_override("font_color", Color(0.3, 0.85, 0.4))
		elif is_current:
			state_lbl.text = "Ready!" if not UserProfile.daily_claimed_today else "✓ Claimed"
			state_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2) if not UserProfile.daily_claimed_today else Color(0.3, 0.85, 0.4))
		else:
			state_lbl.text = "Locked"
			state_lbl.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
		state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		state_lbl.add_theme_font_size_override("font_size", 10)
		cv.add_child(state_lbl)

	if UserProfile.daily_claimed_today:
		_daily_claim_button.text = "✓ ALREADY CLAIMED TODAY (COME BACK TOMORROW)"
		_daily_claim_button.disabled = true
	else:
		_daily_claim_button.text = "🎁 CLAIM TODAY'S REWARD"
		_daily_claim_button.disabled = false


func _on_claim_daily_gift() -> void:
	var res := UserProfile.claim_current_daily_gift()
	if res.get("success", false):
		_show_toast("🎁 %s" % res.get("message"))
		_refresh_moneys_modal()
		_update_profile_ui()
	else:
		_show_toast(res.get("message"))


# ══════════════════════════════════════════════════════════════════════════════
#  C. STORE MODAL (Costumes and Gun Skins with Prices)
# ══════════════════════════════════════════════════════════════════════════════

func _build_store_modal() -> void:
	var res := _create_modal_panel("🛒 BATTLE STORE (COSTUMES & GUN SKINS)", 750, 520)
	_store_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	# Store Tabs
	var tabs_h := HBoxContainer.new()
	tabs_h.add_theme_constant_override("separation", 10)
	content.add_child(tabs_h)

	_store_tab_costumes_btn = Button.new()
	_store_tab_costumes_btn.text = "👕 Costumes & Outfits"
	_store_tab_costumes_btn.custom_minimum_size = Vector2(170, 36)
	_store_tab_costumes_btn.pressed.connect(func(): _switch_store_tab("costumes"))
	tabs_h.add_child(_store_tab_costumes_btn)

	_store_tab_guns_btn = Button.new()
	_store_tab_guns_btn.text = "🔫 Gun Skins & Lasers"
	_store_tab_guns_btn.custom_minimum_size = Vector2(170, 36)
	_store_tab_guns_btn.pressed.connect(func(): _switch_store_tab("guns"))
	tabs_h.add_child(_store_tab_guns_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_h.add_child(spacer)

	_store_balance_label = Label.new()
	_store_balance_label.text = "Your Balance: %d 🪙" % UserProfile.coins
	_store_balance_label.add_theme_font_size_override("font_size", 14)
	_store_balance_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	tabs_h.add_child(_store_balance_label)

	# Scroll Container for Items
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var container_box := VBoxContainer.new()
	container_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(container_box)

	_store_costumes_grid = GridContainer.new()
	_store_costumes_grid.columns = 3
	_store_costumes_grid.add_theme_constant_override("h_separation", 12)
	_store_costumes_grid.add_theme_constant_override("v_separation", 12)
	container_box.add_child(_store_costumes_grid)

	_store_guns_grid = GridContainer.new()
	_store_guns_grid.columns = 3
	_store_guns_grid.add_theme_constant_override("h_separation", 12)
	_store_guns_grid.add_theme_constant_override("v_separation", 12)
	_store_guns_grid.visible = false
	container_box.add_child(_store_guns_grid)


func _switch_store_tab(tab: String) -> void:
	if tab == "costumes":
		_store_costumes_grid.visible = true
		_store_guns_grid.visible = false
	else:
		_store_costumes_grid.visible = false
		_store_guns_grid.visible = true
	_refresh_store_items()


func _refresh_store_items() -> void:
	if is_instance_valid(_store_balance_label):
		_store_balance_label.text = "Your Balance: %d 🪙" % UserProfile.coins

	# 1. Costumes
	for child in _store_costumes_grid.get_children():
		child.queue_free()

	for c_id in UserProfile.COSTUMES.keys():
		var data: Dictionary = UserProfile.COSTUMES[c_id]
		var is_owned: bool = UserProfile.owned_costumes.has(c_id)
		var card := _create_store_item_card(data, is_owned, "costume")
		_store_costumes_grid.add_child(card)

	# 2. Gun Skins
	for child in _store_guns_grid.get_children():
		child.queue_free()

	for g_id in UserProfile.GUN_SKINS.keys():
		var data: Dictionary = UserProfile.GUN_SKINS[g_id]
		var is_owned: bool = UserProfile.owned_gun_skins.has(g_id)
		var card := _create_store_item_card(data, is_owned, "gun_skin")
		_store_guns_grid.add_child(card)


func _create_store_item_card(data: Dictionary, is_owned: bool, item_type: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(220, 200)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.17, 0.24, 0.95)
	style.set_corner_radius_all(10)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = data.get("rarity_color", Color(0.3, 0.4, 0.5))
	style.content_margin_left = 12
	style.content_margin_top = 10
	style.content_margin_right = 12
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	# Rarity badge
	var r_lbl := Label.new()
	r_lbl.text = "★ " + data.get("rarity", "Common").to_upper()
	r_lbl.add_theme_font_size_override("font_size", 10)
	r_lbl.add_theme_color_override("font_color", data.get("rarity_color", Color.WHITE))
	v.add_child(r_lbl)

	# Item Name
	var name_lbl := Label.new()
	name_lbl.text = data.get("name", "")
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(name_lbl)

	# Description
	var desc_lbl := Label.new()
	desc_lbl.text = data.get("description", "")
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	desc_lbl.custom_minimum_size = Vector2(0, 36)
	v.add_child(desc_lbl)

	# Visual Color swatch preview
	var swatch := HBoxContainer.new()
	swatch.add_theme_constant_override("separation", 6)
	v.add_child(swatch)

	if item_type == "costume":
		swatch.add_child(_create_color_pill(data.get("shirt_color", Color.WHITE), "Torso"))
		swatch.add_child(_create_color_pill(data.get("skin_color", Color.WHITE), "Skin"))
		swatch.add_child(_create_color_pill(data.get("pants_color", Color.WHITE), "Pants"))
	else:
		swatch.add_child(_create_color_pill(data.get("laser_color", Color.RED), "Laser"))
		swatch.add_child(_create_color_pill(data.get("gun_body_color", Color.GRAY), "Gun"))

	# Price and Buy button
	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(0, 36)

	if is_owned:
		action_btn.text = "✓ OWNED"
		action_btn.disabled = true
		var own_s := StyleBoxFlat.new()
		own_s.bg_color = Color(0.2, 0.25, 0.32, 0.6)
		own_s.set_corner_radius_all(6)
		action_btn.add_theme_stylebox_override("normal", own_s)
		action_btn.add_theme_color_override("font_color", Color(0.6, 0.8, 0.6))
	else:
		var price: int = data.get("price", 0)
		action_btn.text = "BUY • %d 🪙" % price
		var buy_s := StyleBoxFlat.new()
		buy_s.bg_color = Color(0.12, 0.55, 0.95)
		buy_s.set_corner_radius_all(6)
		action_btn.add_theme_stylebox_override("normal", buy_s)
		action_btn.add_theme_color_override("font_color", Color.WHITE)

		action_btn.pressed.connect(func():
			var success: bool = false
			if item_type == "costume":
				success = UserProfile.buy_costume(data.get("id"))
			else:
				success = UserProfile.buy_gun_skin(data.get("id"))

			if success:
				_show_toast("✓ Purchased %s!" % data.get("name"))
				_refresh_store_items()
				_update_profile_ui()
			else:
				_show_toast("❌ Not enough coins to purchase %s!" % data.get("name"))
		)

	v.add_child(action_btn)
	return card


func _create_color_pill(col: Color, tooltip: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(28, 14)
	p.tooltip_text = tooltip
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", s)
	return p


# ══════════════════════════════════════════════════════════════════════════════
#  D. MY SKINS MODAL (Change costumes or gun skins you own)
# ══════════════════════════════════════════════════════════════════════════════

func _build_my_skins_modal() -> void:
	var res := _create_modal_panel("👕 MY SKINS (EQUIP COSTUMES & GUN SKINS)", 720, 500)
	_my_skins_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	# Tabs
	var tabs_h := HBoxContainer.new()
	tabs_h.add_theme_constant_override("separation", 10)
	content.add_child(tabs_h)

	_locker_tab_costumes_btn = Button.new()
	_locker_tab_costumes_btn.text = "👕 Owned Costumes"
	_locker_tab_costumes_btn.custom_minimum_size = Vector2(170, 36)
	_locker_tab_costumes_btn.pressed.connect(func(): _switch_locker_tab("costumes"))
	tabs_h.add_child(_locker_tab_costumes_btn)

	_locker_tab_guns_btn = Button.new()
	_locker_tab_guns_btn.text = "🔫 Owned Gun Skins"
	_locker_tab_guns_btn.custom_minimum_size = Vector2(170, 36)
	_locker_tab_guns_btn.pressed.connect(func(): _switch_locker_tab("guns"))
	tabs_h.add_child(_locker_tab_guns_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 370)
	content.add_child(scroll)

	var container_box := VBoxContainer.new()
	container_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(container_box)

	_locker_costumes_grid = GridContainer.new()
	_locker_costumes_grid.columns = 3
	_locker_costumes_grid.add_theme_constant_override("h_separation", 12)
	_locker_costumes_grid.add_theme_constant_override("v_separation", 12)
	container_box.add_child(_locker_costumes_grid)

	_locker_guns_grid = GridContainer.new()
	_locker_guns_grid.columns = 3
	_locker_guns_grid.add_theme_constant_override("h_separation", 12)
	_locker_guns_grid.add_theme_constant_override("v_separation", 12)
	_locker_guns_grid.visible = false
	container_box.add_child(_locker_guns_grid)


func _switch_locker_tab(tab: String) -> void:
	if tab == "costumes":
		_locker_costumes_grid.visible = true
		_locker_guns_grid.visible = false
	else:
		_locker_costumes_grid.visible = false
		_locker_guns_grid.visible = true
	_refresh_locker_items()


func _refresh_locker_items() -> void:
	# 1. Costumes
	for child in _locker_costumes_grid.get_children():
		child.queue_free()

	for c_id in UserProfile.owned_costumes:
		if UserProfile.COSTUMES.has(c_id):
			var data: Dictionary = UserProfile.COSTUMES[c_id]
			var is_equipped: bool = (UserProfile.equipped_costume == c_id)
			var card := _create_locker_item_card(data, is_equipped, "costume")
			_locker_costumes_grid.add_child(card)

	# 2. Gun Skins
	for child in _locker_guns_grid.get_children():
		child.queue_free()

	for g_id in UserProfile.owned_gun_skins:
		if UserProfile.GUN_SKINS.has(g_id):
			var data: Dictionary = UserProfile.GUN_SKINS[g_id]
			var is_equipped: bool = (UserProfile.equipped_gun_skin == g_id)
			var card := _create_locker_item_card(data, is_equipped, "gun_skin")
			_locker_guns_grid.add_child(card)


func _create_locker_item_card(data: Dictionary, is_equipped: bool, item_type: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(210, 175)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.17, 0.24, 0.95)
	style.set_corner_radius_all(10)
	style.border_width_left = 2 if is_equipped else 1
	style.border_width_top = 2 if is_equipped else 1
	style.border_width_right = 2 if is_equipped else 1
	style.border_width_bottom = 2 if is_equipped else 1
	style.border_color = Color(0.2, 0.9, 0.4) if is_equipped else data.get("rarity_color", Color.GRAY)
	style.content_margin_left = 12
	style.content_margin_top = 10
	style.content_margin_right = 12
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var r_lbl := Label.new()
	r_lbl.text = "★ " + data.get("rarity", "Common").to_upper()
	r_lbl.add_theme_font_size_override("font_size", 10)
	r_lbl.add_theme_color_override("font_color", data.get("rarity_color", Color.WHITE))
	v.add_child(r_lbl)

	var name_lbl := Label.new()
	name_lbl.text = data.get("name", "")
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(name_lbl)

	# Swatches
	var swatch := HBoxContainer.new()
	swatch.add_theme_constant_override("separation", 6)
	v.add_child(swatch)

	if item_type == "costume":
		swatch.add_child(_create_color_pill(data.get("shirt_color", Color.WHITE), "Torso"))
		swatch.add_child(_create_color_pill(data.get("skin_color", Color.WHITE), "Skin"))
		swatch.add_child(_create_color_pill(data.get("pants_color", Color.WHITE), "Pants"))
	else:
		swatch.add_child(_create_color_pill(data.get("laser_color", Color.RED), "Laser"))
		swatch.add_child(_create_color_pill(data.get("gun_body_color", Color.GRAY), "Gun"))

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 36)

	if is_equipped:
		btn.text = "★ EQUIPPED"
		btn.disabled = true
		var eq_s := StyleBoxFlat.new()
		eq_s.bg_color = Color(0.15, 0.55, 0.25)
		eq_s.set_corner_radius_all(6)
		btn.add_theme_stylebox_override("normal", eq_s)
		btn.add_theme_color_override("font_color", Color.WHITE)
	else:
		btn.text = "EQUIP"
		var n_s := StyleBoxFlat.new()
		n_s.bg_color = Color(0.18, 0.28, 0.45)
		n_s.set_corner_radius_all(6)
		btn.add_theme_stylebox_override("normal", n_s)
		btn.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
		btn.pressed.connect(func():
			if item_type == "costume":
				UserProfile.equip_costume(data.get("id"))
			else:
				UserProfile.equip_gun_skin(data.get("id"))
			_show_toast("✓ Equipped %s!" % data.get("name"))
			_refresh_locker_items()
			if is_instance_valid(_avatar_preview):
				_avatar_preview.refresh_from_profile()
		)

	v.add_child(btn)
	return card


# ══════════════════════════════════════════════════════════════════════════════
#  D. FRIENDS & TEAM MODAL (Upper Play: Accept invites to team & play together)
# ══════════════════════════════════════════════════════════════════════════════

func _build_friends_modal() -> void:
	var res := _create_modal_panel("👥 FRIENDS & TEAM LOBBY", 620, 500)
	_friends_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	# Team Info Section
	_team_info_container = VBoxContainer.new()
	_team_info_container.add_theme_constant_override("separation", 6)
	content.add_child(_team_info_container)

	var team_header := Label.new()
	team_header.text = "CURRENT SQUAD / TEAM STATUS:"
	team_header.add_theme_font_size_override("font_size", 12)
	team_header.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	_team_info_container.add_child(team_header)

	var team_card := PanelContainer.new()
	var t_style := StyleBoxFlat.new()
	t_style.bg_color = Color(0.14, 0.18, 0.26, 0.9)
	t_style.set_corner_radius_all(8)
	t_style.content_margin_left = 12
	t_style.content_margin_top = 10
	t_style.content_margin_right = 12
	t_style.content_margin_bottom = 10
	team_card.add_theme_stylebox_override("panel", t_style)
	_team_info_container.add_child(team_card)

	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 10)
	team_card.add_child(team_row)

	_team_status_label = Label.new()
	_team_status_label.text = "SOLO (Ready to invite or accept team)"
	_team_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_status_label.add_theme_font_size_override("font_size", 14)
	_team_status_label.add_theme_color_override("font_color", Color.WHITE)
	team_row.add_child(_team_status_label)

	_leave_team_btn = Button.new()
	_leave_team_btn.text = "Leave Team"
	_leave_team_btn.custom_minimum_size = Vector2(96, 28)
	var lt_style := StyleBoxFlat.new()
	lt_style.bg_color = Color(0.45, 0.16, 0.18)
	lt_style.set_corner_radius_all(6)
	_leave_team_btn.add_theme_stylebox_override("normal", lt_style)
	_leave_team_btn.add_theme_font_size_override("font_size", 11)
	_leave_team_btn.add_theme_color_override("font_color", Color.WHITE)
	_leave_team_btn.visible = false
	_leave_team_btn.pressed.connect(func():
		UserProfile.leave_team()
		_show_toast("Left team — back to Solo!")
		_refresh_friends_modal()
		_update_profile_ui()
	)
	team_row.add_child(_leave_team_btn)

	# Incoming Team Invites (Crucial feature from prompt!)
	var inv_header := Label.new()
	inv_header.text = "PENDING TEAM INVITATIONS:"
	inv_header.add_theme_font_size_override("font_size", 12)
	inv_header.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	content.add_child(inv_header)

	_friends_invites_container = VBoxContainer.new()
	_friends_invites_container.add_theme_constant_override("separation", 6)
	content.add_child(_friends_invites_container)

	# Friends List
	var list_header := Label.new()
	list_header.text = "ONLINE FRIENDS:"
	list_header.add_theme_font_size_override("font_size", 12)
	list_header.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	content.add_child(list_header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 180)
	content.add_child(scroll)

	_friends_list_container = VBoxContainer.new()
	_friends_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friends_list_container.add_theme_constant_override("separation", 6)
	scroll.add_child(_friends_list_container)


func _refresh_friends_modal() -> void:
	# Update squad card
	if UserProfile.is_in_team:
		_team_status_label.text = "🔥 TEAM ACTIVE: %s & %s (Ready to play together!)" % [UserProfile.player_name, UserProfile.teammate_name]
		_team_status_label.add_theme_color_override("font_color", Color(0.2, 0.9, 0.4))
		if is_instance_valid(_leave_team_btn):
			_leave_team_btn.visible = true
	else:
		_team_status_label.text = "SOLO — Accept an invite below to team up and play together!"
		_team_status_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
		if is_instance_valid(_leave_team_btn):
			_leave_team_btn.visible = false

	# Refresh incoming invites
	for child in _friends_invites_container.get_children():
		child.queue_free()

	if UserProfile.pending_team_invites.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No pending team invites right now."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
		_friends_invites_container.add_child(empty_lbl)
	else:
		for inv in UserProfile.pending_team_invites:
			var sender: String = inv.get("sender", "Friend")
			var card := PanelContainer.new()
			var c_style := StyleBoxFlat.new()
			c_style.bg_color = Color(0.18, 0.22, 0.32, 0.95)
			c_style.set_corner_radius_all(8)
			c_style.border_color = Color(1.0, 0.85, 0.2)
			c_style.border_width_left = 2
			c_style.content_margin_left = 12
			c_style.content_margin_right = 12
			c_style.content_margin_top = 8
			c_style.content_margin_bottom = 8
			card.add_theme_stylebox_override("panel", c_style)
			_friends_invites_container.add_child(card)

			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			card.add_child(h)

			var inv_lbl := Label.new()
			inv_lbl.text = "%s wants to team up with you!" % sender
			inv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			inv_lbl.add_theme_font_size_override("font_size", 14)
			inv_lbl.add_theme_color_override("font_color", Color.WHITE)
			h.add_child(inv_lbl)

			# ACCEPT BUTTON
			var accept_btn := Button.new()
			accept_btn.text = "✓ ACCEPT TEAM"
			accept_btn.custom_minimum_size = Vector2(110, 32)
			var a_style := StyleBoxFlat.new()
			a_style.bg_color = Color(0.12, 0.72, 0.35)
			a_style.set_corner_radius_all(6)
			accept_btn.add_theme_stylebox_override("normal", a_style)
			accept_btn.add_theme_color_override("font_color", Color.WHITE)
			accept_btn.pressed.connect(func():
				UserProfile.accept_team_invite(sender)
				_show_toast("✓ Joined Team with %s! Ready to battle together." % sender)
				_refresh_friends_modal()
				_update_profile_ui()
			)
			h.add_child(accept_btn)

			# DECLINE BUTTON
			var decline_btn := Button.new()
			decline_btn.text = "✕"
			decline_btn.custom_minimum_size = Vector2(32, 32)
			var d_style := StyleBoxFlat.new()
			d_style.bg_color = Color(0.3, 0.15, 0.18)
			d_style.set_corner_radius_all(6)
			decline_btn.add_theme_stylebox_override("normal", d_style)
			decline_btn.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
			decline_btn.pressed.connect(func():
				UserProfile.decline_team_invite(sender)
				_refresh_friends_modal()
				_update_profile_ui()
			)
			h.add_child(decline_btn)

	# Refresh friends list
	for child in _friends_list_container.get_children():
		child.queue_free()

	for f in UserProfile.friends_list:
		var row := PanelContainer.new()
		var r_style := StyleBoxFlat.new()
		r_style.bg_color = Color(0.12, 0.15, 0.22, 0.8)
		r_style.set_corner_radius_all(6)
		r_style.content_margin_left = 10
		r_style.content_margin_right = 10
		r_style.content_margin_top = 6
		r_style.content_margin_bottom = 6
		row.add_theme_stylebox_override("panel", r_style)
		_friends_list_container.add_child(row)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row.add_child(rh)

		var f_name := Label.new()
		f_name.text = f.get("name")
		f_name.add_theme_font_size_override("font_size", 14)
		f_name.add_theme_color_override("font_color", Color.WHITE)
		rh.add_child(f_name)

		var f_stat := Label.new()
		f_stat.text = f.get("status")
		f_stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f_stat.add_theme_font_size_override("font_size", 11)
		f_stat.add_theme_color_override("font_color", Color(0.2, 0.85, 0.5) if "Online" in f.get("status") else Color(0.5, 0.55, 0.65))
		rh.add_child(f_stat)

		var inv_btn := Button.new()
		inv_btn.text = "+ Invite"
		inv_btn.custom_minimum_size = Vector2(75, 28)
		var i_style := StyleBoxFlat.new()
		i_style.bg_color = Color(0.15, 0.35, 0.65)
		i_style.set_corner_radius_all(4)
		inv_btn.add_theme_stylebox_override("normal", i_style)
		inv_btn.add_theme_font_size_override("font_size", 11)
		inv_btn.add_theme_color_override("font_color", Color.WHITE)
		inv_btn.pressed.connect(func():
			UserProfile.invite_friend_to_team(f.get("name"))
			_show_toast("✓ Sent team invite to %s!" % f.get("name"))
			_refresh_friends_modal()
			_update_profile_ui()
		)
		rh.add_child(inv_btn)


# ══════════════════════════════════════════════════════════════════════════════
#  E. NAME EDIT POPUP
# ══════════════════════════════════════════════════════════════════════════════

func _build_name_edit_popup() -> void:
	var res := _create_modal_panel("✏️ CHANGE PLAYER NAME", 400, 220)
	_name_edit_popup = res["panel"]
	var content: VBoxContainer = res["content"]

	var prompt := Label.new()
	prompt.text = "Enter your new display name (visible to all players):"
	prompt.add_theme_font_size_override("font_size", 13)
	prompt.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	content.add_child(prompt)

	_name_input_field = LineEdit.new()
	_name_input_field.custom_minimum_size = Vector2(0, 42)
	_name_input_field.text = UserProfile.player_name
	_name_input_field.placeholder_text = "New player nickname"
	_name_input_field.max_length = 20
	content.add_child(_name_input_field)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	content.add_child(btn_row)

	var save_btn := Button.new()
	save_btn.text = "✓ Save Name"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 38)
	var s_style := StyleBoxFlat.new()
	s_style.bg_color = Color(0.12, 0.55, 0.95)
	s_style.set_corner_radius_all(6)
	save_btn.add_theme_stylebox_override("normal", s_style)
	save_btn.add_theme_color_override("font_color", Color.WHITE)
	save_btn.pressed.connect(_on_save_name_pressed)
	btn_row.add_child(save_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(90, 38)
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.2, 0.25, 0.35, 0.6)
	c_style.set_corner_radius_all(6)
	cancel_btn.add_theme_stylebox_override("normal", c_style)
	cancel_btn.add_theme_color_override("font_color", Color.WHITE)
	cancel_btn.pressed.connect(_close_all_modals)
	btn_row.add_child(cancel_btn)


func _open_name_edit_popup() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_name_edit_popup.visible = true
	_name_input_field.text = UserProfile.player_name
	_name_input_field.grab_focus()


func _on_save_name_pressed() -> void:
	var new_n := _name_input_field.text.strip_edges()
	if not new_n.is_empty():
		UserProfile.set_player_name(new_n)
		_show_toast("✓ Name changed to: %s" % new_n)
	_close_all_modals()
	_update_profile_ui()


# ══════════════════════════════════════════════════════════════════════════════
#  F. MODES MODAL (Select Game Mode)
# ══════════════════════════════════════════════════════════════════════════════

func _build_modes_modal() -> void:
	var res := _create_modal_panel("🎮 SELECT GAME MODE", 620, 460)
	_modes_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	var hint := Label.new()
	hint.text = "Choose how you want to play in the Cyber Arena:"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
	content.add_child(hint)

	_modes_list_container = VBoxContainer.new()
	_modes_list_container.add_theme_constant_override("separation", 10)
	content.add_child(_modes_list_container)


func _refresh_modes_modal() -> void:
	for child in _modes_list_container.get_children():
		child.queue_free()

	for mode in UserProfile.GAME_MODES:
		var mode_id: String = mode.get("id", "classic")
		var is_selected: bool = (UserProfile.selected_mode == mode_id)
		var accent: Color = mode.get("accent_color", Color(0.0, 0.85, 1.0))

		var card := PanelContainer.new()
		var c_style := StyleBoxFlat.new()
		c_style.bg_color = Color(0.16, 0.22, 0.34, 0.96) if is_selected else Color(0.12, 0.15, 0.22, 0.9)
		c_style.set_corner_radius_all(10)
		c_style.border_width_left = 3
		c_style.border_width_top = 2 if is_selected else 1
		c_style.border_width_right = 2 if is_selected else 1
		c_style.border_width_bottom = 2 if is_selected else 1
		c_style.border_color = accent if is_selected else Color(0.28, 0.34, 0.48, 0.7)
		c_style.content_margin_left = 14
		c_style.content_margin_right = 14
		c_style.content_margin_top = 10
		c_style.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", c_style)
		_modes_list_container.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 2)
		row.add_child(info_v)

		var name_lbl := Label.new()
		name_lbl.text = mode.get("name", "Mode")
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", accent if is_selected else Color.WHITE)
		info_v.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = mode.get("description", "")
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
		info_v.add_child(desc_lbl)

		var select_btn := Button.new()
		select_btn.custom_minimum_size = Vector2(115, 38)
		if is_selected:
			select_btn.text = "✓ SELECTED"
			select_btn.disabled = true
			var s_style := StyleBoxFlat.new()
			s_style.bg_color = Color(0.15, 0.55, 0.25)
			s_style.set_corner_radius_all(6)
			select_btn.add_theme_stylebox_override("normal", s_style)
			select_btn.add_theme_color_override("font_color", Color.WHITE)
		else:
			select_btn.text = "SELECT"
			var u_style := StyleBoxFlat.new()
			u_style.bg_color = Color(0.20, 0.30, 0.50)
			u_style.set_corner_radius_all(6)
			select_btn.add_theme_stylebox_override("normal", u_style)
			select_btn.add_theme_color_override("font_color", Color.WHITE)
			select_btn.pressed.connect(func():
				UserProfile.select_mode(mode_id)
				_show_toast("🎮 Mode selected: %s" % mode.get("name"))
				_refresh_modes_modal()
				_update_profile_ui()
			)
		row.add_child(select_btn)


# ══════════════════════════════════════════════════════════════════════════════
#  G. ANOTHER GAME MODAL (Switch to Knockout! Penguin Ice Game or Cyber Arena)
# ══════════════════════════════════════════════════════════════════════════════

func _build_another_game_modal() -> void:
	var res := _create_modal_panel("🎮 ANOTHER GAME — CHOOSE EXPERIENCE", 640, 380)
	_another_game_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	var hint := Label.new()
	hint.text = "Pick another game to jump into right now:"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
	content.add_child(hint)

	# Card 1: Knockout! (Penguin Ice Battle)
	var ko_card := PanelContainer.new()
	var ko_style := StyleBoxFlat.new()
	ko_style.bg_color = Color(0.10, 0.20, 0.34, 0.96)
	ko_style.set_corner_radius_all(12)
	ko_style.border_width_left = 3
	ko_style.border_width_top = 2
	ko_style.border_width_right = 2
	ko_style.border_width_bottom = 2
	ko_style.border_color = Color(0.35, 0.82, 1.0)
	ko_style.content_margin_left = 16
	ko_style.content_margin_right = 16
	ko_style.content_margin_top = 12
	ko_style.content_margin_bottom = 12
	ko_card.add_theme_stylebox_override("panel", ko_style)
	content.add_child(ko_card)

	var ko_row := HBoxContainer.new()
	ko_row.add_theme_constant_override("separation", 14)
	ko_card.add_child(ko_row)

	var ko_info := VBoxContainer.new()
	ko_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ko_info.add_theme_constant_override("separation", 4)
	ko_row.add_child(ko_info)

	var ko_title := Label.new()
	ko_title.text = "🐧 KNOCKOUT! (Penguin Ice Battle)"
	ko_title.add_theme_font_size_override("font_size", 18)
	ko_title.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	ko_info.add_child(ko_title)

	var ko_desc := Label.new()
	ko_desc.text = "Draft a unique penguin color before others take it! Aim your arrow, set launch Power (1-10), reveal all aims, and knock opponents off the shrinking ice arena!"
	ko_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ko_desc.add_theme_font_size_override("font_size", 12)
	ko_desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	ko_info.add_child(ko_desc)

	var ko_btn := Button.new()
	ko_btn.text = "▶ PLAY\nKNOCKOUT!"
	ko_btn.custom_minimum_size = Vector2(130, 56)
	var kob_s := StyleBoxFlat.new()
	kob_s.bg_color = Color(0.15, 0.65, 0.95)
	kob_s.set_corner_radius_all(8)
	ko_btn.add_theme_stylebox_override("normal", kob_s)
	ko_btn.add_theme_font_size_override("font_size", 14)
	ko_btn.add_theme_color_override("font_color", Color.WHITE)
	ko_btn.pressed.connect(func():
		_show_toast("Launching Knockout! Penguin Arena...")
		await get_tree().create_timer(0.3).timeout
		get_tree().change_scene_to_file("res://KnockoutArena.tscn")
	)
	ko_row.add_child(ko_btn)

	# Card 2: Cyber Arena Shooter (Current Game)
	var ca_card := PanelContainer.new()
	var ca_style := ko_style.duplicate() as StyleBoxFlat
	ca_style.bg_color = Color(0.14, 0.16, 0.22, 0.92)
	ca_style.border_color = Color(0.55, 0.58, 0.65)
	ca_card.add_theme_stylebox_override("panel", ca_style)
	content.add_child(ca_card)

	var ca_row := HBoxContainer.new()
	ca_row.add_theme_constant_override("separation", 14)
	ca_card.add_child(ca_row)

	var ca_info := VBoxContainer.new()
	ca_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ca_info.add_theme_constant_override("separation", 4)
	ca_row.add_child(ca_info)

	var ca_title := Label.new()
	ca_title.text = "⚔️ CYBER ARENA SHOOTER"
	ca_title.add_theme_font_size_override("font_size", 17)
	ca_title.add_theme_color_override("font_color", Color.WHITE)
	ca_info.add_child(ca_title)

	var ca_desc := Label.new()
	ca_desc.text = "Tactical laser-aim shootout with 2-way bullets at Round 5 and 3-way bullets at Round 7."
	ca_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ca_desc.add_theme_font_size_override("font_size", 12)
	ca_desc.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	ca_info.add_child(ca_desc)

	var ca_btn := Button.new()
	ca_btn.text = "▶ PLAY"
	ca_btn.custom_minimum_size = Vector2(130, 48)
	var cab_s := StyleBoxFlat.new()
	cab_s.bg_color = Color(0.24, 0.26, 0.32)
	cab_s.set_corner_radius_all(8)
	ca_btn.add_theme_stylebox_override("normal", cab_s)
	ca_btn.add_theme_color_override("font_color", Color.WHITE)
	ca_btn.pressed.connect(func():
		_close_all_modals()
		_on_play_button_pressed()
	)
	ca_row.add_child(ca_btn)


# ══════════════════════════════════════════════════════════════════════════════
#  MODAL NAVIGATION HELPERS
# ══════════════════════════════════════════════════════════════════════════════

func _close_all_modals() -> void:
	_modal_backdrop.visible = false
	_profile_modal.visible = false
	_moneys_modal.visible = false
	_store_modal.visible = false
	_my_skins_modal.visible = false
	_friends_modal.visible = false
	_modes_modal.visible = false
	_another_game_modal.visible = false
	_name_edit_popup.visible = false


func _open_profile_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_profile_modal.visible = true
	_refresh_profile_modal()


func _open_moneys_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_moneys_modal.visible = true
	_refresh_moneys_modal()


func _open_store_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_store_modal.visible = true
	_refresh_store_items()


func _open_my_skins_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_my_skins_modal.visible = true
	_refresh_locker_items()


func _open_friends_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_friends_modal.visible = true
	_refresh_friends_modal()


func _open_modes_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_modes_modal.visible = true
	_refresh_modes_modal()


func _open_another_game_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_another_game_modal.visible = true


# ══════════════════════════════════════════════════════════════════════════════
#  PLAY BUTTON & LAUNCH ARENA
# ══════════════════════════════════════════════════════════════════════════════

func _on_play_button_pressed() -> void:
	_show_toast("Entering Arena Matchmaking...")
	await get_tree().create_timer(0.4).timeout
	get_tree().change_scene_to_file("res://Arena.tscn")


# ══════════════════════════════════════════════════════════════════════════════
#  TOAST SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func _build_toast_notification() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_top = 0.08
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_bottom = 0.08
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = 0
	_toast_panel.offset_bottom = 44
	_toast_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.12, 0.18, 0.95)
	style.set_corner_radius_all(10)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.0, 0.85, 1.0, 0.9)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 10
	style.content_margin_left = 16
	style.content_margin_right = 16
	_toast_panel.add_theme_stylebox_override("panel", style)
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", Color.WHITE)
	_toast_panel.add_child(_toast_label)


func _show_toast(msg: String, duration: float = 2.8) -> void:
	if not is_instance_valid(_toast_label):
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = duration


# ══════════════════════════════════════════════════════════════════════════════
#  UPDATE PROFILE & UI STATE
# ══════════════════════════════════════════════════════════════════════════════

func _update_profile_ui() -> void:
	if not UserProfile:
		return
	if is_instance_valid(_profile_name_label):
		_profile_name_label.text = "%s • LVL %d" % [UserProfile.player_name, UserProfile.level]
		_profile_name_label.visible = true
	if is_instance_valid(_rank_card_username):
		_rank_card_username.text = UserProfile.player_name
	if is_instance_valid(_rank_card_current_rank):
		_rank_card_current_rank.text = str(UserProfile.level)
	if is_instance_valid(_rank_card_next_rank):
		_rank_card_next_rank.text = str(UserProfile.level + 1)
	if is_instance_valid(_rank_card_xp_label):
		_rank_card_xp_label.text = "%d/%d" % [UserProfile.xp, UserProfile.xp_max]
	if is_instance_valid(_rank_card_xp_bar):
		_rank_card_xp_bar.max_value = UserProfile.xp_max
		_rank_card_xp_bar.value = UserProfile.xp
	if is_instance_valid(_my_skins_sub_label):
		_my_skins_sub_label.text = "%d Costumes • %d Gun Skins" % [
			UserProfile.owned_costumes.size(),
			UserProfile.owned_gun_skins.size()
		]
		_my_skins_sub_label.visible = true
	if is_instance_valid(_coins_label):
		_coins_label.text = "%d 🪙" % UserProfile.coins
	if is_instance_valid(_gems_label):
		_gems_label.text = "%d 💎" % UserProfile.gems
	if is_instance_valid(_moneys_gift_badge):
		_moneys_gift_badge.visible = not UserProfile.daily_claimed_today
	if is_instance_valid(_store_balance_label):
		_store_balance_label.text = "Your Balance: %d 🪙" % UserProfile.coins

	# Update friends invite badge
	if is_instance_valid(_friends_badge):
		var count: int = UserProfile.pending_team_invites.size()
		if UserProfile.is_in_team:
			_friends_badge.text = "Team: %s" % UserProfile.teammate_name
			_friends_badge.visible = true
		elif count > 0:
			_friends_badge.text = "%d Invite%s!" % [count, "s" if count > 1 else ""]
			_friends_badge.visible = true
		else:
			_friends_badge.visible = false

	var active_mode: Dictionary = UserProfile.get_active_mode_data()
	if is_instance_valid(_modes_current_label):
		_modes_current_label.text = "%s • %s" % [active_mode.get("name", "Classic Arena"), active_mode.get("subtitle", "")]
		_modes_current_label.visible = true

	# Update play button text based on team status and mode
	if is_instance_valid(_play_button):
		var play_lbl := _play_button.get_meta("title_label") as Label
		var sub_lbl := _play_button.get_meta("sub_label") as Label
		var mode_upper: String = str(active_mode.get("name", "CLASSIC ARENA")).to_upper()
		if is_instance_valid(play_lbl) and is_instance_valid(sub_lbl):
			sub_lbl.visible = true
			if UserProfile.is_in_team:
				play_lbl.text = "PLAY (TEAM)"
				sub_lbl.text = "%s • %s & %s" % [mode_upper, UserProfile.player_name, UserProfile.teammate_name]
			else:
				play_lbl.text = "PLAY"
				sub_lbl.text = "%s • SOLO" % mode_upper
