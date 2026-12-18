# Roblox Cyber Arena & Knockout!

## Game concept
**Roblox Cyber Arena** (including the **Knockout! Penguin Ice Battle** mini-game accessible from the lobby) is a multiplayer tactical arena game built in Godot. In the main arena mode, players move and aim during a countdown, lock their aim and movement when the timer stops, watch a bird's-eye shootout unfold automatically, and survive on a shrinking platform until one player remains.

## Current progress
- [x] Google sign-in screen, player profile, currency, and JSON persistence (`LoginScreen.gd`, `UserProfile.gd`)
- [x] Lobby with 3D avatar preview, store, skin locker, daily gifts, and mode selection (`Lobby.gd`, `LobbyAvatarPreview.gd`, `UserProfile.gd`)
- [x] Round countdown, aim/movement lock, bird's-eye camera, spread shots, and shrinking arena (`GameManager.gd`, `Arena.gd`, `Player.gd`, `Bullet.gd`)
- [x] Enemy movement/aiming, countdown visibility toggle, and break-joints death physics (`Enemy.gd`, `Player.gd`)
- [~] Friends and team invites (`Lobby.gd`, `UserProfile.gd`) — invite/accept/leave team UI and `PLAY (TEAM)` label update work, but full 2-player team spawning/gameplay in the arena is not implemented yet
- [ ] Knockout! Penguin Ice Battle (`KnockoutArena.gd`, `KnockoutPenguin.gd`) — color draft, aiming arrow, power bar (`1..10`), and ice platform shrinking are coded, but launch/collision/edge-fall round resolution still needs polish and bug fixing

## Prototype screenshots
![Lobby screen with 3D avatar preview](Screenshot%202026-12-18%20at%2008.31.35.jpg)
*Main lobby showing player **Nurel** (LVL 2), 3D character customization preview, store/skin/mode/friends controls, and the rank/XP card.*

![Knockout round 1 aiming view](Screenshot%202026-12-18%20at%2008.31.43.jpg)
*Knockout! Round 1 aiming phase showing the player's cyan penguin with a directional aim arrow, Power 9 bar, and opponents on the ice platform.*

## How one feature works
- **Feature:** Aim lock, bird's-eye camera switch, and automatic shootout (`res://GameManager.gd`, `res://Player.gd`, `res://Enemy.gd`, `res://Arena.gd`, `res://Bullet.gd`).
- **How it triggers and runs:** When `_countdown_timer` reaches `0.0` in `GameManager._process`, `_on_countdown_finished()` emits `timer_stopped`. `Player._on_timer_stopped()` disables aiming and movement (`can_aim = false`, `can_move = false`), zeroes `velocity`, and locks `_locked_aim_point` from `_laser_hit_point` (or `_aim_point`). `Enemy._on_timer_stopped()` also freezes movement and aim and reveals the enemy mesh and nametag. `GameManager` then calls `arena.set_bird_eye_active(true)` to switch to `BirdEyeCamera`, waits `0.75` seconds, and calls `_start_shootout_phase()`, emitting `shootout_started` so `Player` and `Enemy` spawn `Bullet` instances along `GameManager.get_bullet_spread_angles()` (1 bullet in rounds 1–4, 2-way spread in rounds 5–6, and 3-way spread in round 7+).
- **What the player sees:** The countdown label switches to `LOCKED`, the view changes to an overhead bird's-eye perspective of the arena, hidden enemies appear in place, and characters fire along their locked aim directions.
- **Effect of one specific change:** Changing `countdown_seconds` in `GameManager.gd` from `10` to `5` (like *Blitz Rush*) cuts aiming and repositioning time in half before `timer_stopped` triggers, making rounds faster and increasing missed or rushed shots.

## Semester 2 roadmap
| Feature | Description | Priority |
| :--- | :--- | :--- |
| Real team & multiplayer arena play | Connect accepted team invites from `Lobby.gd` and `UserProfile.gd` to `Arena.gd` and `GameManager.gd` so teammates actually spawn and play together in matches. | High |
| Smarter enemy AI & edge awareness | Upgrade `Enemy.gd` beyond random floor targets (`_pick_new_move_destination`) and 35% enemy-aim selection so bots react to arena shrinking and obstacles. | High |
| Knockout mode physics & round polish | Refine launch physics, penguin collisions, and ice-edge fall detection in `KnockoutArena.gd` and `KnockoutPenguin.gd` for reliable round resolution. | Medium |
| Audio & hit feedback | Add sound effects and hit/round feedback across `GameManager.gd`, `Player.gd`, and `Bullet.gd`. | Medium |
| Extra controls & keybind support | Add optional on-screen hints/controls or rebindable keys alongside `WASD`, `Space`, and `Q`/`E`. | Low |
```[cite: 1, 2, 5, 8, 11, 13, 17, 19, 22, 24, 27, 33, 35, 36]

---

### Шаг 2. Положи оба скриншота в папку проекта
1. Скопируй файлы `Screenshot 2026-12-18 at 08.31.35.jpg` и `Screenshot 2026-12-18 at 08.31.43.jpg` в корневую папку репозитория (рядом с `README.md` и `project.godot`)[cite: 1, 30, 32, 35, 36].
2. Сохрани обновлённый `README.md` в этой же папке[cite: 1, 32].

---

### Шаг 3. Закоммить и отправь на GitHub
Открой терминал в папке проекта и выполни по очереди:
```bash
git add README.md "Screenshot 2026-12-18 at 08.31.35.jpg" "Screenshot 2026-12-18 at 08.31.43.jpg"
git commit -m "First semester prototype review"
git push
```[cite: 1, 35, 36]

---

### Шаг 4. Проверь и сдай ссылку на коммит
1. Открой свой репозиторий на GitHub и убедись, что в `README.md` отображаются обе картинки, чек-лист и таблица из 3 столбцов[cite: 1].
2. Открой страницу коммита `First semester prototype review`, скопируй из адресной строки ссылку вида `.../commit/...` и отправь её на проверку[cite: 1].
