extends Node

## UserProfile.gd
## Autoload singleton managing Google authentication, player profile,
## costumes, gun skins, store purchases, daily gifts, and team / friends system.

signal profile_updated()
signal currency_updated(coins: int, gems: int)
signal costume_equipped(costume_id: String)
signal gun_skin_equipped(gun_skin_id: String)
signal team_updated(teammate_name: String, is_in_team: bool)
signal daily_gift_claimed(day: int, reward_description: String)
signal mode_selected(mode_id: String)

# ══════════════════════════════════════════════════════════════════════════════
#  GOOGLE ACCOUNTS CATALOG (Preset realistic Google accounts for login)
# ══════════════════════════════════════════════════════════════════════════════
const GOOGLE_ACCOUNTS: Array[Dictionary] = [
	{
		"id": "google_alex",
		"name": "Alex Mercer",
		"email": "alex.mercer99@gmail.com",
		"initial": "A",
		"avatar_color": Color(0.26, 0.52, 0.96), # Google Blue
		"default_coins": 2500,
		"default_gems": 80,
		"level": 7,
		"xp": 420
	},
	{
		"id": "google_sniper",
		"name": "Pro Sniper 99",
		"email": "sniper.pro.gamer@gmail.com",
		"initial": "P",
		"avatar_color": Color(0.92, 0.26, 0.21), # Google Red
		"default_coins": 4200,
		"default_gems": 150,
		"level": 14,
		"xp": 890
	},
	{
		"id": "google_cyber",
		"name": "Cyber Legend",
		"email": "cyber.legend.kg@gmail.com",
		"initial": "C",
		"avatar_color": Color(0.06, 0.66, 0.38), # Google Green
		"default_coins": 7800,
		"default_gems": 320,
		"level": 22,
		"xp": 1450
	}
]

# ══════════════════════════════════════════════════════════════════════════════
#  CATALOGS: COSTUMES & GUN SKINS
# ══════════════════════════════════════════════════════════════════════════════
const COSTUMES: Dictionary = {
	"classic_blue": {
		"id": "classic_blue",
		"name": "Classic Robloxian",
		"description": "Iconic yellow avatar with bright blue shirt and green pants.",
		"rarity": "Common",
		"rarity_color": Color(0.7, 0.7, 0.7),
		"price": 0,
		"currency": "coins",
		"skin_color": Color(1.0, 0.84, 0.0),
		"shirt_color": Color(0.05, 0.42, 0.78),
		"pants_color": Color(0.16, 0.54, 0.26)
	},
	"cyber_ninja": {
		"id": "cyber_ninja",
		"name": "Cyber Ninja",
		"description": "Stealth carbon armor with neon red accents.",
		"rarity": "Epic",
		"rarity_color": Color(0.75, 0.2, 0.95),
		"price": 800,
		"currency": "coins",
		"skin_color": Color(0.22, 0.22, 0.26),
		"shirt_color": Color(0.12, 0.12, 0.16),
		"pants_color": Color(0.08, 0.08, 0.10)
	},
	"toxic_raider": {
		"id": "toxic_raider",
		"name": "Toxic Raider",
		"description": "Radioactive hazard combat suit with bright lime sheen.",
		"rarity": "Rare",
		"rarity_color": Color(0.15, 0.88, 0.35),
		"price": 1000,
		"currency": "coins",
		"skin_color": Color(0.35, 0.95, 0.35),
		"shirt_color": Color(0.06, 0.28, 0.12),
		"pants_color": Color(0.08, 0.20, 0.10)
	},
	"inferno_trooper": {
		"id": "inferno_trooper",
		"name": "Inferno Trooper",
		"description": "Forged in molten lava with magma heat-plates.",
		"rarity": "Epic",
		"rarity_color": Color(0.95, 0.4, 0.1),
		"price": 1200,
		"currency": "coins",
		"skin_color": Color(1.0, 0.4, 0.15),
		"shirt_color": Color(0.7, 0.1, 0.08),
		"pants_color": Color(0.28, 0.04, 0.04)
	},
	"arctic_ghost": {
		"id": "arctic_ghost",
		"name": "Arctic Ghost",
		"description": "Sub-zero blizzard tactical suit with icy cyan plates.",
		"rarity": "Rare",
		"rarity_color": Color(0.2, 0.8, 1.0),
		"price": 900,
		"currency": "coins",
		"skin_color": Color(0.85, 0.95, 1.0),
		"shirt_color": Color(0.12, 0.52, 0.68),
		"pants_color": Color(0.16, 0.28, 0.38)
	},
	"golden_king": {
		"id": "golden_king",
		"name": "Golden Royale",
		"description": "Pure solid 24-Karat gilded armor for ultimate champions.",
		"rarity": "Legendary",
		"rarity_color": Color(1.0, 0.84, 0.0),
		"price": 1800,
		"currency": "coins",
		"skin_color": Color(1.0, 0.88, 0.35),
		"shirt_color": Color(0.92, 0.78, 0.18),
		"pants_color": Color(0.78, 0.62, 0.12)
	}
}

const GUN_SKINS: Dictionary = {
	"crimson_standard": {
		"id": "crimson_standard",
		"name": "Crimson Standard",
		"description": "Factory default tactical blaster with high-visibility red laser.",
		"rarity": "Common",
		"rarity_color": Color(0.7, 0.7, 0.7),
		"price": 0,
		"currency": "coins",
		"laser_color": Color(1.0, 0.08, 0.08, 0.95),
		"gun_body_color": Color(0.14, 0.15, 0.18),
		"gun_accent_color": Color(1.0, 0.15, 0.15)
	},
	"neon_cyan": {
		"id": "neon_cyan",
		"name": "Neon Cyber Cyan",
		"description": "Electrified photon blaster firing a searing cyan laser beam.",
		"rarity": "Rare",
		"rarity_color": Color(0.2, 0.85, 1.0),
		"price": 750,
		"currency": "coins",
		"laser_color": Color(0.0, 0.95, 1.0, 0.95),
		"gun_body_color": Color(0.08, 0.14, 0.24),
		"gun_accent_color": Color(0.0, 0.85, 1.0)
	},
	"toxic_emerald": {
		"id": "toxic_emerald",
		"name": "Toxic Emerald",
		"description": "Radioactive gamma blaster with brilliant lime laser beam.",
		"rarity": "Rare",
		"rarity_color": Color(0.15, 0.88, 0.35),
		"price": 950,
		"currency": "coins",
		"laser_color": Color(0.2, 1.0, 0.25, 0.95),
		"gun_body_color": Color(0.08, 0.22, 0.12),
		"gun_accent_color": Color(0.25, 1.0, 0.35)
	},
	"void_violet": {
		"id": "void_violet",
		"name": "Void Violet",
		"description": "Dark matter emitter focusing an intense violet particle beam.",
		"rarity": "Epic",
		"rarity_color": Color(0.75, 0.2, 0.95),
		"price": 1100,
		"currency": "coins",
		"laser_color": Color(0.85, 0.18, 1.0, 0.95),
		"gun_body_color": Color(0.18, 0.08, 0.25),
		"gun_accent_color": Color(0.85, 0.25, 1.0)
	},
	"hyper_magma": {
		"id": "hyper_magma",
		"name": "Hyper Magma",
		"description": "Overcharged thermite blaster projecting molten orange beam.",
		"rarity": "Epic",
		"rarity_color": Color(0.95, 0.4, 0.1),
		"price": 1300,
		"currency": "coins",
		"laser_color": Color(1.0, 0.45, 0.05, 0.95),
		"gun_body_color": Color(0.25, 0.08, 0.05),
		"gun_accent_color": Color(1.0, 0.5, 0.1)
	},
	"royal_gold": {
		"id": "royal_gold",
		"name": "Royal Gold",
		"description": "Prestige champion gold blaster with concentrated solar beam.",
		"rarity": "Legendary",
		"rarity_color": Color(1.0, 0.84, 0.0),
		"price": 1700,
		"currency": "coins",
		"laser_color": Color(1.0, 0.88, 0.15, 0.95),
		"gun_body_color": Color(0.38, 0.30, 0.10),
		"gun_accent_color": Color(1.0, 0.85, 0.25)
	}
}

# ══════════════════════════════════════════════════════════════════════════════
#  DAILY GIFTS (7-DAY CALENDAR)
# ══════════════════════════════════════════════════════════════════════════════
const DAILY_GIFTS: Array[Dictionary] = [
	{ "day": 1, "reward_type": "coins", "amount": 300, "label": "300 Coins" },
	{ "day": 2, "reward_type": "costume", "item_id": "arctic_ghost", "coins_fallback": 600, "label": "Arctic Ghost Skin" },
	{ "day": 3, "reward_type": "coins", "amount": 600, "label": "600 Coins" },
	{ "day": 4, "reward_type": "gun_skin", "item_id": "neon_cyan", "coins_fallback": 800, "label": "Neon Cyan Laser" },
	{ "day": 5, "reward_type": "coins", "amount": 1000, "label": "1,000 Coins" },
	{ "day": 6, "reward_type": "costume", "item_id": "cyber_ninja", "coins_fallback": 1000, "label": "Cyber Ninja Skin" },
	{ "day": 7, "reward_type": "grand_prize", "coins": 2000, "gun_skin": "royal_gold", "label": "2,000 Coins + Royal Gold" }
]

# ══════════════════════════════════════════════════════════════════════════════
#  GAME MODES CATALOG
# ══════════════════════════════════════════════════════════════════════════════
const GAME_MODES: Array[Dictionary] = [
	{
		"id": "classic",
		"name": "Classic Arena",
		"subtitle": "Standard Battle Royale • 10s Aim",
		"description": "10 opponents on a shrinking arena. 2-way bullets unlock at Round 5, 3-way at Round 7.",
		"countdown_seconds": 10,
		"starting_round": 1,
		"enemy_count": 10,
		"accent_color": Color(1.0, 0.55, 0.12)
	},
	{
		"id": "blitz",
		"name": "Blitz Rush",
		"subtitle": "Fast 5s Aim • Rapid Rounds",
		"description": "Half the aim time! Move fast, lock aim quickly, and survive rapid shrinking rounds.",
		"countdown_seconds": 5,
		"starting_round": 1,
		"enemy_count": 10,
		"accent_color": Color(0.0, 0.85, 1.0)
	},
	{
		"id": "twin_shot",
		"name": "Twin Shot (Rnd 5+)",
		"subtitle": "2-Way Spread From Start",
		"description": "Jump straight into Round 5 with 2-way split bullets! Upgrades to 3-way at Round 7.",
		"countdown_seconds": 8,
		"starting_round": 5,
		"enemy_count": 10,
		"accent_color": Color(0.85, 0.35, 1.0)
	},
	{
		"id": "triple_chaos",
		"name": "Triple Chaos (Rnd 7+)",
		"subtitle": "3-Way Spread • Max Power",
		"description": "Starts at Round 7 with 3-way bullet volleys for everyone in the arena!",
		"countdown_seconds": 8,
		"starting_round": 7,
		"enemy_count": 10,
		"accent_color": Color(1.0, 0.25, 0.35)
	}
]

# ══════════════════════════════════════════════════════════════════════════════
#  ACTIVE USER STATE
# ══════════════════════════════════════════════════════════════════════════════
var is_logged_in: bool = false
var google_id: String = ""
var google_email: String = ""
var player_name: String = "Player"
var avatar_initial: String = "P"
var avatar_color: Color = Color(0.26, 0.52, 0.96)
var coins: int = 2500
var gems: int = 100
var level: int = 5
var xp: int = 350
var xp_max: int = 1000

var owned_costumes: Array[String] = ["classic_blue"]
var equipped_costume: String = "classic_blue"

var owned_gun_skins: Array[String] = ["crimson_standard"]
var equipped_gun_skin: String = "crimson_standard"

var daily_claim_day: int = 1
var daily_claimed_today: bool = false

# Selected Game Mode
var selected_mode: String = "classic"
var matches_played: int = 0
var matches_won: int = 0

# Team / Friends
var teammate_name: String = ""
var is_in_team: bool = false

# Pre-populated friends list
var friends_list: Array[Dictionary] = [
	{ "name": "GhostRider_KG", "status": "Online (In Lobby)", "level": 12, "avatar_color": Color(0.2, 0.6, 1.0) },
	{ "name": "PixelQueen", "status": "Online (In Lobby)", "level": 9, "avatar_color": Color(0.9, 0.3, 0.7) },
	{ "name": "ShadowNinja", "status": "In Arena Match", "level": 18, "avatar_color": Color(0.4, 0.4, 0.5) },
	{ "name": "BishkekSniper", "status": "Offline (2h ago)", "level": 15, "avatar_color": Color(0.3, 0.8, 0.4) }
]

# Pending team invites (from friends wanting to team up!)
var pending_team_invites: Array[Dictionary] = [
	{
		"sender": "GhostRider_KG",
		"message": "Invited you to form a 2-Player Battle Team!",
		"level": 12
	}
]


func _ready() -> void:
	_load_accounts_db()


# ══════════════════════════════════════════════════════════════════════════════
#  AUTHENTICATION & PER-ACCOUNT SAVES
# ══════════════════════════════════════════════════════════════════════════════

const ACCOUNTS_DB_PATH: String = "user://google_accounts_db.json"
const SAVE_PATH: String = "user://user_profile_data.json"
var _accounts_db: Dictionary = {}


func _account_key(email: String) -> String:
	return email.strip_edges().to_lower()


func _seed_default_accounts() -> void:
	for acc in GOOGLE_ACCOUNTS:
		var key := _account_key(acc.get("email", ""))
		if key.is_empty() or _accounts_db.has(key):
			continue
		var col: Color = acc.get("avatar_color", Color(0.26, 0.52, 0.96))
		_accounts_db[key] = {
			"id": acc.get("id", "google_" + key),
			"email": acc.get("email", ""),
			"name": acc.get("name", "Player"),
			"initial": acc.get("initial", "P"),
			"avatar_color_html": col.to_html(),
			"coins": acc.get("default_coins", 2500),
			"gems": acc.get("default_gems", 80),
			"level": acc.get("level", 5),
			"xp": acc.get("xp", 350),
			"owned_costumes": ["classic_blue"],
			"equipped_costume": "classic_blue",
			"owned_gun_skins": ["crimson_standard"],
			"equipped_gun_skin": "crimson_standard",
			"daily_claim_day": 1,
			"daily_claimed_today": false,
			"selected_mode": "classic",
			"matches_played": 0,
			"matches_won": 0
		}


func get_all_saved_accounts() -> Array[Dictionary]:
	if _accounts_db.is_empty():
		_load_accounts_db()
	var result: Array[Dictionary] = []
	for key in _accounts_db.keys():
		var rec: Dictionary = _accounts_db[key]
		var col := Color.from_string(str(rec.get("avatar_color_html", "#4285F4")), Color(0.26, 0.52, 0.96))
		var entry := rec.duplicate(true)
		entry["avatar_color"] = col
		entry["default_coins"] = rec.get("coins", 2500)
		entry["default_gems"] = rec.get("gems", 100)
		result.append(entry)
	return result


func register_google_account(name_str: String, email_str: String) -> Dictionary:
	var clean_name := name_str.strip_edges()
	var clean_email := email_str.strip_edges().to_lower()
	if clean_name.is_empty():
		return { "success": false, "message": "Please enter your player name." }
	if clean_email.is_empty() or not ("@" in clean_email):
		return { "success": false, "message": "Please enter a valid Google email (e.g. name@gmail.com)." }

	var key := _account_key(clean_email)
	if _accounts_db.has(key):
		return { "success": false, "message": "This Google account already exists! Select it to sign in." }

	var palette: Array[Color] = [
		Color(0.26, 0.52, 0.96),
		Color(0.92, 0.26, 0.21),
		Color(0.06, 0.66, 0.38),
		Color(0.96, 0.70, 0.08),
		Color(0.62, 0.28, 0.92)
	]
	var chosen_col: Color = palette[clean_name.length() % palette.size()]
	var new_rec := {
		"id": "google_" + str(Time.get_unix_time_from_system()) + "_" + str(randi() % 1000),
		"email": clean_email,
		"name": clean_name.substr(0, 20),
		"initial": clean_name.substr(0, 1).to_upper(),
		"avatar_color_html": chosen_col.to_html(),
		"avatar_color": chosen_col,
		"coins": 2500,
		"gems": 100,
		"level": 1,
		"xp": 0,
		"owned_costumes": ["classic_blue"],
		"equipped_costume": "classic_blue",
		"owned_gun_skins": ["crimson_standard"],
		"equipped_gun_skin": "crimson_standard",
		"daily_claim_day": 1,
		"daily_claimed_today": false,
		"selected_mode": "classic",
		"matches_played": 0,
		"matches_won": 0
	}
	_accounts_db[key] = new_rec
	_save_accounts_db()
	login_with_google(new_rec)
	return { "success": true, "account": new_rec }


func login_or_signup_google(name_str: String, email_str: String) -> Dictionary:
	var clean_email := email_str.strip_edges().to_lower()
	if clean_email.is_empty() or not ("@" in clean_email):
		return { "success": false, "message": "Please enter a valid Google email (e.g. name@gmail.com)." }

	var key := _account_key(clean_email)
	if _accounts_db.has(key):
		var existing: Dictionary = _accounts_db[key]
		login_with_google(existing)
		return { "success": true, "account": existing, "created": false }

	var clean_name := name_str.strip_edges()
	if clean_name.is_empty():
		clean_name = clean_email.split("@")[0].capitalize()
	var res := register_google_account(clean_name, clean_email)
	if res.get("success", false):
		res["created"] = true
	return res


func login_with_google(account_data: Dictionary) -> void:
	var email_str: String = str(account_data.get("email", "user@gmail.com"))
	var key := _account_key(email_str)
	var saved: Dictionary = _accounts_db.get(key, {})
	var src: Dictionary = saved if not saved.is_empty() else account_data

	google_id = src.get("id", account_data.get("id", "google_custom"))
	google_email = src.get("email", email_str)
	player_name = src.get("name", account_data.get("name", "Gamer"))
	avatar_initial = src.get("initial", player_name.substr(0, 1).to_upper())
	if src.has("avatar_color_html"):
		avatar_color = Color.from_string(str(src["avatar_color_html"]), Color(0.26, 0.52, 0.96))
	else:
		avatar_color = account_data.get("avatar_color", Color(0.26, 0.52, 0.96))

	coins = int(src.get("coins", account_data.get("default_coins", 2500)))
	gems = int(src.get("gems", account_data.get("default_gems", 80)))
	level = int(src.get("level", account_data.get("level", 1)))
	xp = int(src.get("xp", account_data.get("xp", 0)))

	var saved_costumes = src.get("owned_costumes", ["classic_blue"])
	if saved_costumes is Array and not saved_costumes.is_empty():
		owned_costumes = Array(saved_costumes, TYPE_STRING, &"", null)
	else:
		owned_costumes = ["classic_blue"]
	equipped_costume = str(src.get("equipped_costume", "classic_blue"))

	var saved_guns = src.get("owned_gun_skins", ["crimson_standard"])
	if saved_guns is Array and not saved_guns.is_empty():
		owned_gun_skins = Array(saved_guns, TYPE_STRING, &"", null)
	else:
		owned_gun_skins = ["crimson_standard"]
	equipped_gun_skin = str(src.get("equipped_gun_skin", "crimson_standard"))

	daily_claim_day = int(src.get("daily_claim_day", 1))
	daily_claimed_today = bool(src.get("daily_claimed_today", false))
	selected_mode = str(src.get("selected_mode", "classic"))
	matches_played = int(src.get("matches_played", 0))
	matches_won = int(src.get("matches_won", 0))

	is_logged_in = true
	save_profile()
	profile_updated.emit()
	print("[UserProfile] Signed in with Google: %s (%s) — %d coins, %d costumes, %d guns" % [
		player_name, google_email, coins, owned_costumes.size(), owned_gun_skins.size()
	])


func logout() -> void:
	is_logged_in = false
	save_profile()
	profile_updated.emit()


# ══════════════════════════════════════════════════════════════════════════════
#  PROFILE EDITING
# ══════════════════════════════════════════════════════════════════════════════

func set_player_name(new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed.length() > 0:
		player_name = trimmed.substr(0, 20)
		avatar_initial = player_name.substr(0, 1).to_upper()
		save_profile()
		profile_updated.emit()
		print("[UserProfile] Player name updated to: %s" % player_name)


# ══════════════════════════════════════════════════════════════════════════════
#  STORE & CUSTOMIZATION
# ══════════════════════════════════════════════════════════════════════════════

func buy_costume(costume_id: String) -> bool:
	if not COSTUMES.has(costume_id):
		return false
	if owned_costumes.has(costume_id):
		return false # already owned
	var info: Dictionary = COSTUMES[costume_id]
	var price: int = info.get("price", 0)
	if coins < price:
		return false # Not enough coins

	coins -= price
	owned_costumes.append(costume_id)
	save_profile()
	currency_updated.emit(coins, gems)
	profile_updated.emit()
	print("[UserProfile] Successfully bought costume: %s" % costume_id)
	return true


func buy_gun_skin(gun_skin_id: String) -> bool:
	if not GUN_SKINS.has(gun_skin_id):
		return false
	if owned_gun_skins.has(gun_skin_id):
		return false
	var info: Dictionary = GUN_SKINS[gun_skin_id]
	var price: int = info.get("price", 0)
	if coins < price:
		return false

	coins -= price
	owned_gun_skins.append(gun_skin_id)
	save_profile()
	currency_updated.emit(coins, gems)
	profile_updated.emit()
	print("[UserProfile] Successfully bought gun skin: %s" % gun_skin_id)
	return true


func equip_costume(costume_id: String) -> bool:
	if not owned_costumes.has(costume_id):
		return false
	equipped_costume = costume_id
	save_profile()
	costume_equipped.emit(costume_id)
	profile_updated.emit()
	print("[UserProfile] Equipped costume: %s" % costume_id)
	return true


func equip_gun_skin(gun_skin_id: String) -> bool:
	if not owned_gun_skins.has(gun_skin_id):
		return false
	equipped_gun_skin = gun_skin_id
	save_profile()
	gun_skin_equipped.emit(gun_skin_id)
	profile_updated.emit()
	print("[UserProfile] Equipped gun skin: %s" % gun_skin_id)
	return true


func get_active_costume_data() -> Dictionary:
	return COSTUMES.get(equipped_costume, COSTUMES["classic_blue"])


func get_active_gun_skin_data() -> Dictionary:
	return GUN_SKINS.get(equipped_gun_skin, GUN_SKINS["crimson_standard"])


func select_mode(mode_id: String) -> void:
	for mode in GAME_MODES:
		if mode.get("id") == mode_id:
			selected_mode = mode_id
			save_profile()
			mode_selected.emit(mode_id)
			profile_updated.emit()
			return


func get_active_mode_data() -> Dictionary:
	for mode in GAME_MODES:
		if mode.get("id") == selected_mode:
			return mode
	return GAME_MODES[0]


func add_rewards(coins_earned: int, xp_earned: int, won: bool = false) -> void:
	coins += coins_earned
	xp += xp_earned
	while xp >= xp_max:
		xp -= xp_max
		level += 1
	if won:
		matches_won += 1
	save_profile()
	currency_updated.emit(coins, gems)
	profile_updated.emit()


func record_match_played() -> void:
	matches_played += 1
	save_profile()
	profile_updated.emit()


# ══════════════════════════════════════════════════════════════════════════════
#  DAILY GIFTS
# ══════════════════════════════════════════════════════════════════════════════

func claim_current_daily_gift() -> Dictionary:
	if daily_claimed_today:
		return { "success": false, "message": "Already claimed today! Come back tomorrow." }

	var gift_idx: int = (daily_claim_day - 1) % DAILY_GIFTS.size()
	var gift: Dictionary = DAILY_GIFTS[gift_idx]
	var reward_type: String = gift.get("reward_type", "coins")
	var reward_desc: String = ""

	match reward_type:
		"coins":
			var amt: int = gift.get("amount", 250)
			coins += amt
			reward_desc = "+%d Coins added to your balance!" % amt
		"costume":
			var item_id: String = gift.get("item_id", "")
			if not owned_costumes.has(item_id):
				owned_costumes.append(item_id)
				reward_desc = "Unlocked Costume: %s!" % COSTUMES[item_id]["name"]
			else:
				var fallback: int = gift.get("coins_fallback", 500)
				coins += fallback
				reward_desc = "Costume already owned! Converted to +%d Coins!" % fallback
		"gun_skin":
			var item_id: String = gift.get("item_id", "")
			if not owned_gun_skins.has(item_id):
				owned_gun_skins.append(item_id)
				reward_desc = "Unlocked Gun Skin: %s!" % GUN_SKINS[item_id]["name"]
			else:
				var fallback: int = gift.get("coins_fallback", 500)
				coins += fallback
				reward_desc = "Gun Skin already owned! Converted to +%d Coins!" % fallback
		"grand_prize":
			var c_amt: int = gift.get("coins", 2000)
			coins += c_amt
			var g_id: String = gift.get("gun_skin", "royal_gold")
			if not owned_gun_skins.has(g_id):
				owned_gun_skins.append(g_id)
			reward_desc = "GRAND REWARD: +%d Coins and Royal Gold Gun Skin!" % c_amt

	daily_claimed_today = true
	daily_claim_day += 1
	save_profile()
	currency_updated.emit(coins, gems)
	daily_gift_claimed.emit(daily_claim_day - 1, reward_desc)
	profile_updated.emit()

	return { "success": true, "message": reward_desc, "reward_label": gift.get("label", "") }


# ══════════════════════════════════════════════════════════════════════════════
#  FRIENDS & TEAM SYSTEM
# ══════════════════════════════════════════════════════════════════════════════

func accept_team_invite(sender_name: String) -> void:
	teammate_name = sender_name
	is_in_team = true

	# Remove from pending invites
	var remaining: Array[Dictionary] = []
	for inv in pending_team_invites:
		if inv.get("sender") != sender_name:
			remaining.append(inv)
	pending_team_invites = remaining

	team_updated.emit(teammate_name, is_in_team)
	profile_updated.emit()
	print("[UserProfile] Team invite accepted! In team with: %s" % teammate_name)


func decline_team_invite(sender_name: String) -> void:
	var remaining: Array[Dictionary] = []
	for inv in pending_team_invites:
		if inv.get("sender") != sender_name:
			remaining.append(inv)
	pending_team_invites = remaining
	profile_updated.emit()
	print("[UserProfile] Team invite declined from: %s" % sender_name)


func leave_team() -> void:
	teammate_name = ""
	is_in_team = false
	team_updated.emit(teammate_name, is_in_team)
	profile_updated.emit()
	print("[UserProfile] Left the team.")


func invite_friend_to_team(friend_name: String) -> void:
	teammate_name = friend_name
	is_in_team = true
	team_updated.emit(teammate_name, is_in_team)
	profile_updated.emit()
	print("[UserProfile] Formed team with friend: %s" % friend_name)


# ══════════════════════════════════════════════════════════════════════════════
#  PERSISTENCE (PER-GOOGLE-ACCOUNT DATABASE)
# ══════════════════════════════════════════════════════════════════════════════

func save_profile() -> void:
	var data := {
		"is_logged_in": is_logged_in,
		"id": google_id,
		"google_id": google_id,
		"email": google_email,
		"google_email": google_email,
		"name": player_name,
		"player_name": player_name,
		"initial": avatar_initial,
		"avatar_initial": avatar_initial,
		"avatar_color_html": avatar_color.to_html(),
		"coins": coins,
		"gems": gems,
		"level": level,
		"xp": xp,
		"owned_costumes": owned_costumes,
		"equipped_costume": equipped_costume,
		"owned_gun_skins": owned_gun_skins,
		"equipped_gun_skin": equipped_gun_skin,
		"daily_claim_day": daily_claim_day,
		"daily_claimed_today": daily_claimed_today,
		"selected_mode": selected_mode,
		"matches_played": matches_played,
		"matches_won": matches_won
	}

	if not google_email.is_empty():
		var key := _account_key(google_email)
		_accounts_db[key] = data
		_save_accounts_db()

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func _save_accounts_db() -> void:
	var payload := {
		"accounts": _accounts_db
	}
	var file := FileAccess.open(ACCOUNTS_DB_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func _load_accounts_db() -> void:
	_accounts_db.clear()
	if FileAccess.file_exists(ACCOUNTS_DB_PATH):
		var file := FileAccess.open(ACCOUNTS_DB_PATH, FileAccess.READ)
		if file:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary and parsed.get("accounts") is Dictionary:
				_accounts_db = parsed["accounts"]
	_seed_default_accounts()
	_save_accounts_db()
	load_saved_profile()


func load_saved_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var json_str := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		is_logged_in = parsed.get("is_logged_in", false)
		google_id = parsed.get("google_id", "")
		google_email = parsed.get("google_email", "")
		player_name = parsed.get("player_name", "Player")
		avatar_initial = parsed.get("avatar_initial", "P")
		if parsed.has("avatar_color_html"):
			avatar_color = Color.from_string(str(parsed["avatar_color_html"]), Color(0.26, 0.52, 0.96))
		coins = int(parsed.get("coins", 2500))
		gems = int(parsed.get("gems", 100))
		level = int(parsed.get("level", 5))
		xp = int(parsed.get("xp", 350))
		var saved_costumes = parsed.get("owned_costumes", ["classic_blue"])
		if saved_costumes is Array:
			owned_costumes = Array(saved_costumes, TYPE_STRING, &"", null)
		equipped_costume = parsed.get("equipped_costume", "classic_blue")
		var saved_gun_skins = parsed.get("owned_gun_skins", ["crimson_standard"])
		if saved_gun_skins is Array:
			owned_gun_skins = Array(saved_gun_skins, TYPE_STRING, &"", null)
		equipped_gun_skin = parsed.get("equipped_gun_skin", "crimson_standard")
		daily_claim_day = int(parsed.get("daily_claim_day", 1))
		daily_claimed_today = bool(parsed.get("daily_claimed_today", false))
		selected_mode = str(parsed.get("selected_mode", "classic"))
		matches_played = int(parsed.get("matches_played", 0))
		matches_won = int(parsed.get("matches_won", 0))
