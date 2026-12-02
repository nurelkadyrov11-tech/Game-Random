extends Control

## Lobby.gd
## Main game lobby featuring Profile, Daily Gifts, Store, Costumes Locker,
## 3D Avatar Preview, Friends & Team acceptance system, and Play button.

# ── Top Left Profile UI ───────────────────────────────────────────────────────
var _profile_avatar_label: Label
var _profile_avatar_panel: PanelContainer
var _profile_name_label: Label
var _profile_email_label: Label
var _profile_level_label: Label
var _profile_xp_bar: ProgressBar
var _coins_label: Label
var _gems_label: Label
var _team_status_label: Label

# Name Edit Dialog
var _name_edit_popup: PanelContainer
var _name_input_field: LineEdit

# ── Modals / Panels ───────────────────────────────────────────────────────────
var _modal_backdrop: ColorRect
var _daily_gifts_modal: PanelContainer
var _store_modal: PanelContainer
var _costumes_modal: PanelContainer
var _friends_modal: PanelContainer

# Modal internal containers
var _daily_gifts_grid: GridContainer
var _daily_claim_button: Button
var _daily_status_label: Label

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
var _friends_badge: Label

# Toast notification
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# 3D Avatar Preview Reference
var _avatar_preview: LobbyAvatarPreview
var _play_button: Button
var _friends_button: Button
var _daily_gift_btn: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_3d_viewport_background()
	_build_ui()
	_update_profile_ui()

	# Connect UserProfile signals
	if UserProfile:
		UserProfile.profile_updated.connect(_update_profile_ui)
		UserProfile.currency_updated.connect(func(c, g): _update_profile_ui())
		UserProfile.team_updated.connect(func(_t, _in_t): _update_profile_ui())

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

	# Studio Camera
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.35, 3.4)
	cam.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)
	cam.current = true
	cam.fov = 50.0
	world_3d.add_child(cam)

	# Studio Lighting
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-35.0, 45.0, 0.0)
	key_light.light_color = Color(1.0, 0.98, 0.92)
	key_light.light_energy = 1.3
	world_3d.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-20.0, -135.0, 0.0)
	fill_light.light_color = Color(0.15, 0.45, 0.9)
	fill_light.light_energy = 0.8
	world_3d.add_child(fill_light)

	var back_light := DirectionalLight3D.new()
	back_light.rotation_degrees = Vector3(15.0, 180.0, 0.0)
	back_light.light_color = Color(0.0, 0.8, 1.0)
	back_light.light_energy = 1.5
	world_3d.add_child(back_light)

	# World Environment (Dark studio background)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.06, 0.08, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.18, 0.22, 0.3)
	env.environment = environment
	world_3d.add_child(env)

	# 3D Avatar Preview on Podium
	_avatar_preview = LobbyAvatarPreview.new()
	_avatar_preview.position = Vector3(0.0, 0.0, 0.0)
	world_3d.add_child(_avatar_preview)


# ══════════════════════════════════════════════════════════════════════════════
#  2D LOBBY UI CONSTRUCTION
# ══════════════════════════════════════════════════════════════════════════════

func _build_ui() -> void:
	# ── TOP-LEFT: Profile Card ────────────────────────────────────────────────
	_build_profile_card()

	# ── LEFT-SIDE: Menu Stack (Gift, Store, Costumes) ─────────────────────────
	_build_left_side_menu()

	# ── BOTTOM-RIGHT: Friends & Bigger Play Button ───────────────────────────
	_build_bottom_right_controls()

	# ── MODAL POPUPS (Daily Gifts, Store, Costumes, Friends, Name Edit) ───────
	_build_modal_layer()

	# ── TOAST NOTIFICATION ───────────────────────────────────────────────────
	_build_toast_notification()


# ══════════════════════════════════════════════════════════════════════════════
#  1. TOP-LEFT PROFILE CARD
# ══════════════════════════════════════════════════════════════════════════════

func _build_profile_card() -> void:
	var profile_panel := PanelContainer.new()
	profile_panel.anchor_left = 0.0
	profile_panel.anchor_top = 0.0
	profile_panel.offset_left = 24.0
	profile_panel.offset_top = 20.0
	profile_panel.custom_minimum_size = Vector2(340, 115)

	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.09, 0.12, 0.18, 0.88)
	p_style.set_corner_radius_all(14)
	p_style.border_width_left = 1
	p_style.border_width_top = 1
	p_style.border_width_right = 1
	p_style.border_width_bottom = 1
	p_style.border_color = Color(0.24, 0.32, 0.48, 0.8)
	p_style.shadow_color = Color(0, 0, 0, 0.5)
	p_style.shadow_size = 12
	p_style.content_margin_left = 16
	p_style.content_margin_top = 14
	p_style.content_margin_right = 16
	p_style.content_margin_bottom = 14
	profile_panel.add_theme_stylebox_override("panel", p_style)
	add_child(profile_panel)

	var main_h := HBoxContainer.new()
	main_h.add_theme_constant_override("separation", 14)
	profile_panel.add_child(main_h)

	# Avatar Circle
	_profile_avatar_panel = PanelContainer.new()
	_profile_avatar_panel.custom_minimum_size = Vector2(56, 56)
	var av_style := StyleBoxFlat.new()
	av_style.bg_color = UserProfile.avatar_color
	av_style.set_corner_radius_all(28)
	av_style.border_width_left = 2
	av_style.border_width_top = 2
	av_style.border_width_right = 2
	av_style.border_width_bottom = 2
	av_style.border_color = Color(0.0, 0.85, 1.0, 0.9)
	_profile_avatar_panel.add_theme_stylebox_override("panel", av_style)
	main_h.add_child(_profile_avatar_panel)

	_profile_avatar_label = Label.new()
	_profile_avatar_label.text = UserProfile.avatar_initial
	_profile_avatar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_avatar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_profile_avatar_label.add_theme_font_size_override("font_size", 24)
	_profile_avatar_label.add_theme_color_override("font_color", Color.WHITE)
	_profile_avatar_panel.add_child(_profile_avatar_label)

	# Info column
	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 3)
	main_h.add_child(info_v)

	# Name + Edit button row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	info_v.add_child(name_row)

	_profile_name_label = Label.new()
	_profile_name_label.text = UserProfile.player_name
	_profile_name_label.add_theme_font_size_override("font_size", 18)
	_profile_name_label.add_theme_color_override("font_color", Color.WHITE)
	name_row.add_child(_profile_name_label)

	var edit_btn := Button.new()
	edit_btn.text = "✎ Change Name"
	edit_btn.custom_minimum_size = Vector2(95, 24)
	var edit_style := StyleBoxFlat.new()
	edit_style.bg_color = Color(0.18, 0.24, 0.35, 0.7)
	edit_style.set_corner_radius_all(6)
	edit_style.content_margin_left = 6
	edit_style.content_margin_right = 6
	edit_btn.add_theme_stylebox_override("normal", edit_style)
	edit_btn.add_theme_font_size_override("font_size", 11)
	edit_btn.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	edit_btn.pressed.connect(_open_name_edit_popup)
	name_row.add_child(edit_btn)

	# Email row
	_profile_email_label = Label.new()
	_profile_email_label.text = UserProfile.google_email
	_profile_email_label.add_theme_font_size_override("font_size", 11)
	_profile_email_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.85, 0.8))
	info_v.add_child(_profile_email_label)

	# Level & Currency row
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 12)
	info_v.add_child(stats_row)

	_profile_level_label = Label.new()
	_profile_level_label.text = "LVL %d" % UserProfile.level
	_profile_level_label.add_theme_font_size_override("font_size", 13)
	_profile_level_label.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	stats_row.add_child(_profile_level_label)

	_coins_label = Label.new()
	_coins_label.text = "%d 🪙" % UserProfile.coins
	_coins_label.add_theme_font_size_override("font_size", 13)
	_coins_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	stats_row.add_child(_coins_label)

	_gems_label = Label.new()
	_gems_label.text = "%d 💎" % UserProfile.gems
	_gems_label.add_theme_font_size_override("font_size", 13)
	_gems_label.add_theme_color_override("font_color", Color(0.3, 0.85, 1.0))
	stats_row.add_child(_gems_label)

	# Switch Account / Logout mini button
	var logout_btn := Button.new()
	logout_btn.text = "⇄ Switch Account"
	logout_btn.custom_minimum_size = Vector2(100, 20)
	var log_style := StyleBoxFlat.new()
	log_style.bg_color = Color(0.12, 0.15, 0.22, 0.5)
	log_style.set_corner_radius_all(4)
	logout_btn.add_theme_stylebox_override("normal", log_style)
	logout_btn.add_theme_font_size_override("font_size", 10)
	logout_btn.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	logout_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://LoginScreen.tscn"))
	info_v.add_child(logout_btn)


# ══════════════════════════════════════════════════════════════════════════════
#  2. LEFT-SIDE MENU (Gift, Store, Costumes)
# ══════════════════════════════════════════════════════════════════════════════

func _build_left_side_menu() -> void:
	var left_vbox := VBoxContainer.new()
	left_vbox.anchor_left = 0.0
	left_vbox.anchor_top = 0.0
	left_vbox.offset_left = 24.0
	left_vbox.offset_top = 155.0
	left_vbox.custom_minimum_size = Vector2(230, 0)
	left_vbox.add_theme_constant_override("separation", 14)
	add_child(left_vbox)

	# ── 1. GIFT BLOCK (Daily gifts for them) ──
	_daily_gift_btn = _create_left_menu_button(
		"🎁 DAILY GIFTS",
		"Free coins & skins every day!",
		Color(1.0, 0.80, 0.2),
		Color(0.25, 0.18, 0.06, 0.9)
	)
	_daily_gift_btn.pressed.connect(_open_daily_gifts_modal)
	left_vbox.add_child(_daily_gift_btn)

	# ── 2. STORE (Under Gift: Costumes and gun skins to buy) ──
	var store_btn := _create_left_menu_button(
		"🛒 STORE",
		"Buy Costumes & Gun Skins",
		Color(0.0, 0.85, 1.0),
		Color(0.06, 0.18, 0.28, 0.9)
	)
	store_btn.pressed.connect(_open_store_modal)
	left_vbox.add_child(store_btn)

	# ── 3. COSTUMES (Under Store: Change skins or gun skins you have) ──
	var costumes_btn := _create_left_menu_button(
		"👕 COSTUMES & SKINS",
		"Equip your unlocked skins",
		Color(0.85, 0.35, 1.0),
		Color(0.22, 0.08, 0.28, 0.9)
	)
	costumes_btn.pressed.connect(_open_costumes_modal)
	left_vbox.add_child(costumes_btn)


func _create_left_menu_button(title: String, subtitle: String, accent_col: Color, bg_col: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(230, 68)

	var norm_style := StyleBoxFlat.new()
	norm_style.bg_color = bg_col
	norm_style.set_corner_radius_all(12)
	norm_style.border_width_left = 3
	norm_style.border_width_top = 1
	norm_style.border_width_right = 1
	norm_style.border_width_bottom = 1
	norm_style.border_color = accent_col
	norm_style.shadow_color = Color(0, 0, 0, 0.4)
	norm_style.shadow_size = 8
	norm_style.content_margin_left = 14
	norm_style.content_margin_right = 14
	norm_style.content_margin_top = 10
	norm_style.content_margin_bottom = 10

	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = bg_col.lightened(0.12)
	hover_style.set_corner_radius_all(12)
	hover_style.border_width_left = 4
	hover_style.border_width_top = 2
	hover_style.border_width_right = 2
	hover_style.border_width_bottom = 2
	hover_style.border_color = accent_col.lightened(0.2)
	hover_style.content_margin_left = 14
	hover_style.content_margin_right = 14
	hover_style.content_margin_top = 10
	hover_style.content_margin_bottom = 10

	btn.add_theme_stylebox_override("normal", norm_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style)

	var v_box := VBoxContainer.new()
	v_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_box.add_theme_constant_override("separation", 2)
	btn.add_child(v_box)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	v_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", accent_col)
	v_box.add_child(sub_lbl)

	return btn


# ══════════════════════════════════════════════════════════════════════════════
#  3. BOTTOM-RIGHT CONTROLS (Friends button & Bigger Play button)
# ══════════════════════════════════════════════════════════════════════════════

func _build_bottom_right_controls() -> void:
	var br_vbox := VBoxContainer.new()
	br_vbox.anchor_left = 1.0
	br_vbox.anchor_top = 1.0
	br_vbox.anchor_right = 1.0
	br_vbox.anchor_bottom = 1.0
	br_vbox.offset_left = -310.0
	br_vbox.offset_top = -185.0
	br_vbox.offset_right = -30.0
	br_vbox.offset_bottom = -25.0
	br_vbox.add_theme_constant_override("separation", 14)
	add_child(br_vbox)

	# ── UPPER PLAY: FRIENDS BUTTON (Where you can accept to be in team) ──
	_friends_button = Button.new()
	_friends_button.custom_minimum_size = Vector2(280, 52)

	var f_style := StyleBoxFlat.new()
	f_style.bg_color = Color(0.12, 0.17, 0.25, 0.95)
	f_style.set_corner_radius_all(10)
	f_style.border_width_left = 2
	f_style.border_width_top = 1
	f_style.border_width_right = 1
	f_style.border_width_bottom = 1
	f_style.border_color = Color(0.0, 0.85, 1.0, 0.8)
	f_style.content_margin_left = 14
	f_style.content_margin_right = 14

	var f_hover := f_style.duplicate() as StyleBoxFlat
	f_hover.bg_color = Color(0.18, 0.24, 0.35, 0.98)
	f_hover.border_color = Color(0.3, 0.95, 1.0, 1.0)

	_friends_button.add_theme_stylebox_override("normal", f_style)
	_friends_button.add_theme_stylebox_override("hover", f_hover)
	_friends_button.pressed.connect(_open_friends_modal)
	br_vbox.add_child(_friends_button)

	var f_hbox := HBoxContainer.new()
	f_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	f_hbox.add_theme_constant_override("separation", 8)
	_friends_button.add_child(f_hbox)

	var f_icon_lbl := Label.new()
	f_icon_lbl.text = "👥"
	f_icon_lbl.add_theme_font_size_override("font_size", 18)
	f_hbox.add_child(f_icon_lbl)

	var f_title := Label.new()
	f_title.text = "FRIENDS & TEAM"
	f_title.add_theme_font_size_override("font_size", 14)
	f_title.add_theme_color_override("font_color", Color.WHITE)
	f_hbox.add_child(f_title)

	_friends_badge = Label.new()
	_friends_badge.text = "(1 Invite!)"
	_friends_badge.add_theme_font_size_override("font_size", 12)
	_friends_badge.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	f_hbox.add_child(_friends_badge)

	# ── BOTTOM RIGHT: BIGGER PLAY BUTTON ──
	_play_button = Button.new()
	_play_button.custom_minimum_size = Vector2(280, 80)

	var play_style := StyleBoxFlat.new()
	play_style.bg_color = Color(0.95, 0.45, 0.08, 1.0)
	play_style.set_corner_radius_all(14)
	play_style.border_width_left = 3
	play_style.border_width_top = 3
	play_style.border_width_right = 3
	play_style.border_width_bottom = 3
	play_style.border_color = Color(1.0, 0.85, 0.3, 1.0)
	play_style.shadow_color = Color(0.9, 0.4, 0.0, 0.5)
	play_style.shadow_size = 18
	play_style.shadow_offset = Vector2(0, 4)

	var play_hover := play_style.duplicate() as StyleBoxFlat
	play_hover.bg_color = Color(1.0, 0.55, 0.15, 1.0)
	play_hover.border_color = Color(1.0, 1.0, 0.6, 1.0)
	play_hover.shadow_size = 24

	_play_button.add_theme_stylebox_override("normal", play_style)
	_play_button.add_theme_stylebox_override("hover", play_hover)
	_play_button.add_theme_stylebox_override("pressed", play_hover)
	_play_button.pressed.connect(_on_play_button_pressed)
	br_vbox.add_child(_play_button)

	var play_vbox := VBoxContainer.new()
	play_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	play_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_vbox.add_theme_constant_override("separation", 2)
	_play_button.add_child(play_vbox)

	var play_text := Label.new()
	play_text.text = "⚔️  PLAY MATCH"
	play_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play_text.add_theme_font_size_override("font_size", 24)
	play_text.add_theme_color_override("font_color", Color.WHITE)
	play_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	play_text.add_theme_constant_override("shadow_offset_x", 2)
	play_text.add_theme_constant_override("shadow_offset_y", 2)
	play_vbox.add_child(play_text)

	var play_sub := Label.new()
	play_sub.text = "SOLO ARENA BATTLE"
	play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play_sub.add_theme_font_size_override("font_size", 12)
	play_sub.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	play_vbox.add_child(play_sub)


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

	_build_daily_gifts_modal()
	_build_store_modal()
	_build_costumes_modal()
	_build_friends_modal()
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
#  A. DAILY GIFTS MODAL
# ══════════════════════════════════════════════════════════════════════════════

func _build_daily_gifts_modal() -> void:
	var res := _create_modal_panel("🎁 7-DAY DAILY GIFTS REWARD CALENDAR", 680, 420)
	_daily_gifts_modal = res["panel"]
	var content: VBoxContainer = res["content"]

	_daily_status_label = Label.new()
	_daily_status_label.text = "Claim your daily reward to get free Coins, Costumes, and Gun Skins!"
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
		_refresh_daily_gifts_grid()
		_update_profile_ui()
	else:
		_show_toast(res.get("message"))


# ══════════════════════════════════════════════════════════════════════════════
#  B. STORE MODAL (Under Gift: Costumes and Gun Skins with Prices)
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

	var store_bal := Label.new()
	store_bal.text = "Your Balance: %d 🪙" % UserProfile.coins
	store_bal.add_theme_font_size_override("font_size", 14)
	store_bal.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	tabs_h.add_child(store_bal)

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
#  C. COSTUMES / LOCKER MODAL (Under Store: Change skins or gun skins)
# ══════════════════════════════════════════════════════════════════════════════

func _build_costumes_modal() -> void:
	var res := _create_modal_panel("👕 WARDROBE & LOCKER (EQUIP SKINS)", 720, 500)
	_costumes_modal = res["panel"]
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

	_team_status_label = Label.new()
	_team_status_label.text = "SOLO (Ready to invite or accept team)"
	_team_status_label.add_theme_font_size_override("font_size", 14)
	_team_status_label.add_theme_color_override("font_color", Color.WHITE)
	team_card.add_child(_team_status_label)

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
	else:
		_team_status_label.text = "SOLO — Accept an invite below to team up and play together!"
		_team_status_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))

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
#  MODAL NAVIGATION HELPERS
# ══════════════════════════════════════════════════════════════════════════════

func _close_all_modals() -> void:
	_modal_backdrop.visible = false
	_daily_gifts_modal.visible = false
	_store_modal.visible = false
	_costumes_modal.visible = false
	_friends_modal.visible = false
	_name_edit_popup.visible = false


func _open_daily_gifts_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_daily_gifts_modal.visible = true
	_refresh_daily_gifts_grid()


func _open_store_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_store_modal.visible = true
	_refresh_store_items()


func _open_costumes_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_costumes_modal.visible = true
	_refresh_locker_items()


func _open_friends_modal() -> void:
	_close_all_modals()
	_modal_backdrop.visible = true
	_friends_modal.visible = true
	_refresh_friends_modal()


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
		_profile_name_label.text = UserProfile.player_name
	if is_instance_valid(_profile_avatar_label):
		_profile_avatar_label.text = UserProfile.avatar_initial
	if is_instance_valid(_profile_email_label):
		_profile_email_label.text = UserProfile.google_email
	if is_instance_valid(_profile_level_label):
		_profile_level_label.text = "LVL %d" % UserProfile.level
	if is_instance_valid(_coins_label):
		_coins_label.text = "%d 🪙" % UserProfile.coins
	if is_instance_valid(_gems_label):
		_gems_label.text = "%d 💎" % UserProfile.gems

	# Update friends invite badge
	if is_instance_valid(_friends_badge):
		var count: int = UserProfile.pending_team_invites.size()
		if count > 0:
			_friends_badge.text = "(%d Invite%s!)" % [count, "s" if count > 1 else ""]
			_friends_badge.visible = true
		else:
			_friends_badge.visible = false

	# Update play button text based on team status
	if is_instance_valid(_play_button):
		var play_v := _play_button.get_child(0) as VBoxContainer
		if is_instance_valid(play_v):
			var play_lbl := play_v.get_child(0) as Label
			var sub_lbl := play_v.get_child(1) as Label
			if UserProfile.is_in_team:
				play_lbl.text = "⚔️  PLAY (TEAM OF 2)"
				sub_lbl.text = "SQUAD: %s & %s" % [UserProfile.player_name, UserProfile.teammate_name]
			else:
				play_lbl.text = "⚔️  PLAY MATCH"
				sub_lbl.text = "SOLO ARENA BATTLE"
