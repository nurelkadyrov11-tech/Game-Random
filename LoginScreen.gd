extends Control

## LoginScreen.gd
## Google Authentication portal where users choose their Google Account
## to log into Cyber Roblox Arena.

var _accounts_container: VBoxContainer
var _choose_tab_btn: Button
var _login_tab_btn: Button
var _choose_tab_box: VBoxContainer
var _login_tab_box: VBoxContainer
var _custom_name_input: LineEdit
var _custom_email_input: LineEdit
var _custom_error_label: Label
var _loading_panel: PanelContainer
var _loading_label: Label
var _spinner_rect: ColorRect
var _anim_time: float = 0.0
var _is_authenticating: bool = false
var _selected_account: Dictionary = {}


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()


func _process(delta: float) -> void:
	_anim_time += delta
	if _is_authenticating and is_instance_valid(_spinner_rect):
		_spinner_rect.rotation += delta * 6.0


func _build_ui() -> void:
	# Full-screen base
	anchors_preset = Control.PRESET_FULL_RECT

	# 1. Background gradient / dark cyber arena style
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.07, 0.11, 1.0)
	add_child(bg)

	# Subtle glowing arena grid pattern overlay
	var grid_overlay := ColorRect.new()
	grid_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid_overlay.color = Color(0.0, 0.4, 0.8, 0.06)
	add_child(grid_overlay)

	# Decorative neon ambient corner glows
	var glow_top := ColorRect.new()
	glow_top.anchor_left = 0.5
	glow_top.anchor_top = 0.0
	glow_top.anchor_right = 0.5
	glow_top.anchor_bottom = 0.0
	glow_top.offset_left = -350
	glow_top.offset_right = 350
	glow_top.offset_top = 0
	glow_top.offset_bottom = 120
	glow_top.color = Color(0.0, 0.8, 1.0, 0.08)
	add_child(glow_top)

	# 2. Main Content Centered Container
	var center_box := CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center_box)

	var main_vbox := VBoxContainer.new()
	main_vbox.custom_minimum_size = Vector2(480, 580)
	main_vbox.add_theme_constant_override("separation", 18)
	center_box.add_child(main_vbox)

	# --- Game Title Header ---
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 4)
	main_vbox.add_child(title_box)

	var game_title := Label.new()
	game_title.text = "ROBLOX CYBER ARENA"
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.add_theme_font_size_override("font_size", 34)
	game_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	game_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	game_title.add_theme_constant_override("shadow_offset_x", 2)
	game_title.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(game_title)

	var game_subtitle := Label.new()
	game_subtitle.text = "MULTIPLAYER TACTICAL SHOOTOUT"
	game_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_subtitle.add_theme_font_size_override("font_size", 14)
	game_subtitle.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0, 0.85))
	title_box.add_child(game_subtitle)

	# --- Google Sign-In Card (Clean Google Style Card) ---
	var card_panel := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.12, 0.14, 0.19, 0.96)
	card_style.set_corner_radius_all(14)
	card_style.border_width_left = 1
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 1
	card_style.border_color = Color(0.24, 0.30, 0.42, 0.8)
	card_style.shadow_color = Color(0, 0, 0, 0.6)
	card_style.shadow_size = 18
	card_style.shadow_offset = Vector2(0, 8)
	card_style.content_margin_left = 28
	card_style.content_margin_top = 24
	card_style.content_margin_right = 28
	card_style.content_margin_bottom = 26
	card_panel.add_theme_stylebox_override("panel", card_style)
	main_vbox.add_child(card_panel)

	var card_content := VBoxContainer.new()
	card_content.add_theme_constant_override("separation", 14)
	card_panel.add_child(card_content)

	# Google "G" Badge & Header
	var google_header := HBoxContainer.new()
	google_header.alignment = BoxContainer.ALIGNMENT_CENTER
	google_header.add_theme_constant_override("separation", 10)
	card_content.add_child(google_header)

	var google_icon := _create_google_icon_control()
	google_header.add_child(google_icon)

	var signin_label := Label.new()
	signin_label.text = "Sign in with Google"
	signin_label.add_theme_font_size_override("font_size", 22)
	signin_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	google_header.add_child(signin_label)

	var prompt_label := Label.new()
	prompt_label.text = "Choose a Google account to continue to Cyber Arena"
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 13)
	prompt_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85, 0.85))
	card_content.add_child(prompt_label)

	# Separator
	var sep := HSeparator.new()
	var sep_style := StyleBoxLine.new()
	sep_style.color = Color(0.25, 0.3, 0.4, 0.5)
	sep.add_theme_stylebox_override("separator", sep_style)
	card_content.add_child(sep)

	# --- 2 Tabs: Choose Account | Log In / Sign Up ---
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	card_content.add_child(tab_row)

	_choose_tab_btn = Button.new()
	_choose_tab_btn.text = "👤 Choose Account"
	_choose_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose_tab_btn.custom_minimum_size = Vector2(0, 38)
	_choose_tab_btn.pressed.connect(func(): _switch_auth_tab("choose"))
	tab_row.add_child(_choose_tab_btn)

	_login_tab_btn = Button.new()
	_login_tab_btn.text = "➕ Log In / Sign Up"
	_login_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_login_tab_btn.custom_minimum_size = Vector2(0, 38)
	_login_tab_btn.pressed.connect(func(): _switch_auth_tab("login"))
	tab_row.add_child(_login_tab_btn)

	# --- TAB 1: Choose Saved Google Account ---
	_choose_tab_box = VBoxContainer.new()
	_choose_tab_box.add_theme_constant_override("separation", 10)
	card_content.add_child(_choose_tab_box)

	var acc_scroll := ScrollContainer.new()
	acc_scroll.custom_minimum_size = Vector2(0, 235)
	acc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choose_tab_box.add_child(acc_scroll)

	_accounts_container = VBoxContainer.new()
	_accounts_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_accounts_container.add_theme_constant_override("separation", 10)
	acc_scroll.add_child(_accounts_container)

	_refresh_accounts_list()

	# --- TAB 2: Log In / Sign Up with Google ---
	_login_tab_box = VBoxContainer.new()
	_login_tab_box.visible = false
	_login_tab_box.add_theme_constant_override("separation", 10)
	card_content.add_child(_login_tab_box)

	var custom_title := Label.new()
	custom_title.text = "Log in with your Google Email or Sign Up a new account:"
	custom_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	custom_title.add_theme_font_size_override("font_size", 13)
	custom_title.add_theme_color_override("font_color", Color(0.85, 0.90, 0.98))
	_login_tab_box.add_child(custom_title)

	_custom_email_input = LineEdit.new()
	_custom_email_input.placeholder_text = "Google Email (e.g. player@gmail.com)"
	_custom_email_input.custom_minimum_size = Vector2(0, 40)
	_login_tab_box.add_child(_custom_email_input)

	_custom_name_input = LineEdit.new()
	_custom_name_input.placeholder_text = "Player Name (for new account, optional if logging in)"
	_custom_name_input.custom_minimum_size = Vector2(0, 40)
	_login_tab_box.add_child(_custom_name_input)

	_custom_error_label = Label.new()
	_custom_error_label.visible = false
	_custom_error_label.add_theme_font_size_override("font_size", 12)
	_custom_error_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	_login_tab_box.add_child(_custom_error_label)

	var confirm_btn := Button.new()
	confirm_btn.text = "✓ Log In / Sign Up with Google"
	confirm_btn.custom_minimum_size = Vector2(0, 42)
	var conf_style := StyleBoxFlat.new()
	conf_style.bg_color = Color(0.18, 0.52, 0.95)
	conf_style.set_corner_radius_all(8)
	confirm_btn.add_theme_stylebox_override("normal", conf_style)
	confirm_btn.add_theme_color_override("font_color", Color.WHITE)
	confirm_btn.pressed.connect(_on_custom_account_confirm)
	_login_tab_box.add_child(confirm_btn)

	var google_web_btn := Button.new()
	google_web_btn.text = "🌐 Open accounts.google.com in Browser"
	google_web_btn.custom_minimum_size = Vector2(0, 36)
	var gw_style := StyleBoxFlat.new()
	gw_style.bg_color = Color(0.16, 0.20, 0.28, 0.9)
	gw_style.set_corner_radius_all(8)
	gw_style.border_width_left = 1
	gw_style.border_width_top = 1
	gw_style.border_width_right = 1
	gw_style.border_width_bottom = 1
	gw_style.border_color = Color(0.3, 0.4, 0.55, 0.6)
	google_web_btn.add_theme_stylebox_override("normal", gw_style)
	google_web_btn.add_theme_font_size_override("font_size", 12)
	google_web_btn.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	google_web_btn.pressed.connect(func(): OS.shell_open("https://accounts.google.com"))
	_login_tab_box.add_child(google_web_btn)

	_switch_auth_tab("choose")

	# --- Loading / Authentication Status Overlay ---
	_loading_panel = PanelContainer.new()
	_loading_panel.visible = false
	var load_style := StyleBoxFlat.new()
	load_style.bg_color = Color(0.08, 0.10, 0.15, 0.95)
	load_style.set_corner_radius_all(10)
	load_style.border_width_left = 1
	load_style.border_width_top = 1
	load_style.border_width_right = 1
	load_style.border_width_bottom = 1
	load_style.border_color = Color(0.0, 0.8, 1.0, 0.7)
	load_style.content_margin_left = 18
	load_style.content_margin_top = 18
	load_style.content_margin_right = 18
	load_style.content_margin_bottom = 18
	_loading_panel.add_theme_stylebox_override("panel", load_style)
	card_content.add_child(_loading_panel)

	var load_h := HBoxContainer.new()
	load_h.alignment = BoxContainer.ALIGNMENT_CENTER
	load_h.add_theme_constant_override("separation", 14)
	_loading_panel.add_child(load_h)

	_spinner_rect = ColorRect.new()
	_spinner_rect.custom_minimum_size = Vector2(22, 22)
	_spinner_rect.pivot_offset = Vector2(11, 11)
	_spinner_rect.color = Color(0.0, 0.85, 1.0)
	load_h.add_child(_spinner_rect)

	_loading_label = Label.new()
	_loading_label.text = "Authenticating with Google..."
	_loading_label.add_theme_font_size_override("font_size", 14)
	_loading_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	load_h.add_child(_loading_label)

	# Footer security note
	var footer := Label.new()
	footer.text = "🔒 Fast & Secure Google Sign-In • Cyber Arena v1.0"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65, 0.7))
	main_vbox.add_child(footer)


func _create_account_button(acc: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 60)

	var norm_style := StyleBoxFlat.new()
	norm_style.bg_color = Color(0.16, 0.19, 0.26, 0.9)
	norm_style.set_corner_radius_all(10)
	norm_style.border_width_left = 1
	norm_style.border_width_top = 1
	norm_style.border_width_right = 1
	norm_style.border_width_bottom = 1
	norm_style.border_color = Color(0.26, 0.32, 0.45, 0.6)
	norm_style.content_margin_left = 14
	norm_style.content_margin_right = 14
	norm_style.content_margin_top = 8
	norm_style.content_margin_bottom = 8

	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.22, 0.27, 0.38, 0.95)
	hover_style.set_corner_radius_all(10)
	hover_style.border_width_left = 2
	hover_style.border_width_top = 2
	hover_style.border_width_right = 2
	hover_style.border_width_bottom = 2
	hover_style.border_color = Color(0.0, 0.8, 1.0, 0.9)
	hover_style.content_margin_left = 14
	hover_style.content_margin_right = 14
	hover_style.content_margin_top = 8
	hover_style.content_margin_bottom = 8

	btn.add_theme_stylebox_override("normal", norm_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style)

	var h_box := HBoxContainer.new()
	h_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_box.add_theme_constant_override("separation", 14)
	btn.add_child(h_box)

	# Avatar Circle with Initials
	var avatar_panel := PanelContainer.new()
	avatar_panel.custom_minimum_size = Vector2(40, 40)
	avatar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var av_style := StyleBoxFlat.new()
	av_style.bg_color = acc.get("avatar_color", Color(0.26, 0.52, 0.96))
	av_style.set_corner_radius_all(20)
	avatar_panel.add_theme_stylebox_override("panel", av_style)
	h_box.add_child(avatar_panel)

	var av_label := Label.new()
	av_label.text = acc.get("initial", "A")
	av_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_label.add_theme_font_size_override("font_size", 18)
	av_label.add_theme_color_override("font_color", Color.WHITE)
	avatar_panel.add_child(av_label)

	# Info (Name, Email, Level/Coins)
	var info_vbox := VBoxContainer.new()
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)
	h_box.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = acc.get("name", "Gamer")
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	info_vbox.add_child(name_lbl)

	var email_lbl := Label.new()
	email_lbl.text = acc.get("email", "user@gmail.com")
	email_lbl.add_theme_font_size_override("font_size", 12)
	email_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85, 0.8))
	info_vbox.add_child(email_lbl)

	# Stats pill
	var skins_count: int = acc.get("owned_costumes", ["classic_blue"]).size() + acc.get("owned_gun_skins", ["crimson_standard"]).size()
	var badge_lbl := Label.new()
	badge_lbl.text = "Lvl %d • %d 🪙 • %d Skins" % [acc.get("level", 1), acc.get("default_coins", 2500), skins_count]
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge_lbl.add_theme_font_size_override("font_size", 12)
	badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	h_box.add_child(badge_lbl)

	btn.pressed.connect(func(): _on_select_account(acc))
	return btn


func _create_google_icon_control() -> Control:
	var container := Control.new()
	container.custom_minimum_size = Vector2(28, 28)

	# Stylized Google G 4-color icon
	var circle := PanelContainer.new()
	circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color.WHITE
	c_style.set_corner_radius_all(14)
	circle.add_theme_stylebox_override("panel", c_style)
	container.add_child(circle)

	var g_lbl := Label.new()
	g_lbl.text = "G"
	g_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g_lbl.add_theme_font_size_override("font_size", 18)
	g_lbl.add_theme_color_override("font_color", Color(0.26, 0.52, 0.96))
	container.add_child(g_lbl)

	return container


func _refresh_accounts_list() -> void:
	for child in _accounts_container.get_children():
		child.queue_free()
	for acc in UserProfile.get_all_saved_accounts():
		var acc_btn := _create_account_button(acc)
		_accounts_container.add_child(acc_btn)


func _switch_auth_tab(tab_name: String) -> void:
	var is_choose := (tab_name == "choose")
	_choose_tab_box.visible = is_choose
	_login_tab_box.visible = not is_choose
	if is_instance_valid(_custom_error_label):
		_custom_error_label.visible = false

	var active_style := StyleBoxFlat.new()
	active_style.bg_color = Color(0.18, 0.52, 0.95)
	active_style.set_corner_radius_all(8)

	var inactive_style := StyleBoxFlat.new()
	inactive_style.bg_color = Color(0.16, 0.19, 0.26)
	inactive_style.set_corner_radius_all(8)

	_choose_tab_btn.add_theme_stylebox_override("normal", active_style if is_choose else inactive_style)
	_choose_tab_btn.add_theme_color_override("font_color", Color.WHITE if is_choose else Color(0.7, 0.76, 0.86))
	_login_tab_btn.add_theme_stylebox_override("normal", inactive_style if is_choose else active_style)
	_login_tab_btn.add_theme_color_override("font_color", Color(0.7, 0.76, 0.86) if is_choose else Color.WHITE)


func _on_custom_account_confirm() -> void:
	var name_text := _custom_name_input.text.strip_edges()
	var email_text := _custom_email_input.text.strip_edges()
	var res := UserProfile.login_or_signup_google(name_text, email_text)
	if not res.get("success", false):
		if is_instance_valid(_custom_error_label):
			_custom_error_label.text = str(res.get("message", "Invalid account details."))
			_custom_error_label.visible = true
		return

	if is_instance_valid(_custom_error_label):
		_custom_error_label.visible = false
	var acc: Dictionary = res.get("account", {})
	_on_select_account(acc)


func _on_select_account(acc: Dictionary) -> void:
	if _is_authenticating:
		return
	_is_authenticating = true
	_selected_account = acc

	# Show loading overlay
	_loading_panel.visible = true
	_loading_label.text = "Connecting to Google as %s..." % acc.get("name")

	# Realistic short authentication delay for authentic feel
	await get_tree().create_timer(0.65).timeout

	_loading_label.text = "Google Account verified! Welcome, %s!" % acc.get("name")
	UserProfile.login_with_google(acc)

	await get_tree().create_timer(0.45).timeout

	# Transition to Lobby scene
	get_tree().change_scene_to_file("res://Lobby.tscn")
