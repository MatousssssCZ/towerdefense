extends Node
## Řízení hry: menu → bitva → výsledek. Posouvá simulaci pevným krokem 1/60 s
## (1× nebo 2× kroků za reálnou sekundu), předává vstup jako příkazy bitvě
## a události zobrazení a měření. Logiku bitvy neobsahuje.

const Data = preload("res://scripts/core/data.gd")
const Version = preload("res://scripts/core/version.gd")
const Art = preload("res://scripts/view/art.gd")
const BattleView = preload("res://scripts/view/battle_view.gd")
const Hud = preload("res://scripts/view/hud.gd")
const Fig = preload("res://scripts/view/figures.gd")
const Recorder = preload("res://scripts/measure/recorder.gd")
const Report = preload("res://scripts/measure/report.gd")

const MAX_STEPS_PER_FRAME := 12

var data
var art
var view
var hud
var menu: Control
var battle
var recorder
var runs: Array = []        # odehrané lidské partie (pro export měření)
var human_count := 0

var difficulty := "normal"
var hp_source := "original"
var speed := 1
var acc := 0.0
var mode := "menu"          # menu | battle | preview | stress
var result_shown := false
var dev_open := false
var menu_status: Label
var listeners: Array = []   # odběratelé událostí (testy)


func _ready() -> void:
	data = Data.new()
	art = Art.new()
	art.load_manifest()
	view = BattleView.new()
	view.art = art
	view.name = "Mapa"
	add_child(view)
	hud = Hud.new()
	hud.main = self
	hud.name = "UI"
	add_child(hud)
	if not data.load_main():
		_show_data_error()
		return
	_build_menu()
	show_menu()
	if OS.get_cmdline_user_args().has("--selftest"):
		_selftest.call_deferred()


## Kontrola sestavení: data, otisk a jedna celá partie bez obrazu. Volání:
## Bramblewatch.exe --headless -- --selftest
func _selftest() -> void:
	const Strategy = preload("res://scripts/measure/strategy.gd")
	var b = data.create_battle("normal", "proposed")
	var st = Strategy.new()
	st.setup(["MCBMAA", "321456321456321456", true])
	while b.phase == "prep":
		st.prepare(b)
		b.start_wave()
		while b.phase == "wave":
			b.step()
	print("SELFTEST data=%s otisk=%s profil=%s vysledek=%s vlna=%d zivoty=%d zlato=%d grafika=%d/%d chyby_grafiky=%d" % [
		data.errors.is_empty(), data.fingerprint().left(12), b.actual_profile, b.phase, b.wave, b.lives, b.gold,
		art.SPEC.size() - art.missing_ids().size(), art.SPEC.size(), art.load_errors.size()])
	get_tree().quit(0 if b.phase == "won" or b.phase == "lost" else 1)


func _show_data_error() -> void:
	var l := Label.new()
	l.text = "Chyba v herních datech:\n" + "\n".join(data.errors)
	l.position = Vector2(60, 200)
	l.add_theme_font_size_override("font_size", 28)
	hud.add_child(l)
	hud.top.visible = false
	hud.bottom.visible = false


# ---------------------------------------------------------------- menu

func _build_menu() -> void:
	menu = Control.new()
	menu.theme = hud.theme_ui
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(menu)
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.09, 0.05, 0.5)
	dim.size = Vector2(1920, 1080)
	menu.add_child(dim)
	var box := PanelContainer.new()
	menu.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	box.add_child(v)
	var title = hud._label(v, "Bramblewatch", 84, Fig.MODROTISK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub = hud._label(v, "U jabloně · verze %s" % Version.VERSION, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._label(v, "Zvol obtížnost:", 30).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var group := ButtonGroup.new()
	for d in [["easy", "Lehká"], ["normal", "Normální"], ["hard", "Těžká"]]:
		var b: Button = hud._button(row, d[1], func(): difficulty = d[0], 34)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(220, 76)
		b.button_pressed = d[0] == difficulty
		b.name = "diff_" + d[0]
	var play: Button = hud._button(v, "Hrát", func(): start_game(), 40)
	play.custom_minimum_size = Vector2(0, 90)
	play.name = "play"
	hud._button(v, "Vývojář…", func(): _toggle_dev(), 24).name = "dev_toggle"
	var dev := VBoxContainer.new()
	dev.name = "dev"
	dev.visible = false
	dev.add_theme_constant_override("separation", 8)
	v.add_child(dev)
	var src := HBoxContainer.new()
	src.add_theme_constant_override("separation", 10)
	dev.add_child(src)
	hud._label(src, "Zdroj HP:", 24).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sg := ButtonGroup.new()
	for s in ["original", "proposed"]:
		var b: Button = hud._button(src, s, func(): hp_source = s, 24)
		b.toggle_mode = true
		b.button_group = sg
		b.button_pressed = s == hp_source
		b.name = "src_" + s
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	dev.add_child(r2)
	hud._button(r2, "Výtvarný náhled", func(): start_preview(), 24)
	hud._button(r2, "Zátěžový test", func(): start_stress(), 24)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 10)
	dev.add_child(r3)
	hud._button(r3, "Exportovat měření", func(): export_measurements(), 24)
	hud._button(r3, "Otevřít složku měření", func(): open_reports(), 24)
	hud._button(r3, "Seznam chybějící grafiky", func(): export_missing_art(), 24)
	menu_status = hud._label(dev, "", 22)
	menu_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_status.custom_minimum_size = Vector2(900, 0)
	box.reset_size()
	box.position = (Vector2(1920, 1080) - box.get_combined_minimum_size()) * 0.5
	menu.set_meta("box", box)


func _toggle_dev() -> void:
	dev_open = not dev_open
	var dev := menu.find_child("dev", true, false)
	dev.visible = dev_open
	var box: PanelContainer = menu.get_meta("box")
	box.reset_size()
	box.position = (Vector2(1920, 1080) - box.get_combined_minimum_size()) * 0.5


func show_menu() -> void:
	mode = "menu"
	hud.clear_overlay()
	menu.visible = true
	hud.top.visible = false
	hud.bottom.visible = false
	if battle == null:
		# pozadí menu: prázdná mapa
		battle = data.create_battle(difficulty, "original")
		battle.sandbox = true
		view.set_battle(battle)


# ---------------------------------------------------------------- bitva

func start_game() -> void:
	_new_battle(false)


func _new_battle(sandbox: bool) -> void:
	menu.visible = false
	hud.clear_overlay()
	hud.top.visible = true
	hud.bottom.visible = true
	battle = data.create_battle(difficulty, hp_source)
	battle.sandbox = sandbox
	speed = 1
	acc = 0.0
	result_shown = false
	view.set_battle(battle)
	recorder = null
	if not sandbox:
		mode = "battle"
		human_count += 1
		recorder = Recorder.new()
		recorder.start(battle, "human-%03d" % human_count, "human")
		runs.append(recorder)


func start_preview() -> void:
	_new_battle(true)
	mode = "preview"
	battle.gold = 100000
	for i in battle.slots.size():
		var p: String = str(battle.L.slots[i].get("preview", "empty"))
		if p != "empty" and p != "":
			battle.build(i, p)
	battle.drain_events()
	battle.gold = 0


func start_stress() -> void:
	start_preview()
	mode = "stress"
	battle.gold = 100000
	battle.build(2, "barracks")   # parcela 03: druhá kasárna = 6 vojáků
	battle.gold = 0
	# 20 protivníků rozložených po cestě, část u stanovišť
	battle.phase = "wave"
	battle.wave = 1
	battle.schedule = []
	var types := ["bandit", "wolf", "armored"]
	for i in 20:
		var prog := 250.0 + i * 120.0
		battle.debug_spawn(types[i % 3], prog)
	battle.drain_events()


func _process(delta: float) -> void:
	if battle == null:
		return
	if mode != "menu" and not battle.paused:
		if battle.phase == "wave":
			acc += delta * speed
			var n := 0
			while acc >= 1.0 / 60.0 and n < MAX_STEPS_PER_FRAME and battle.phase == "wave":
				battle.step()
				acc -= 1.0 / 60.0
				n += 1
				_dispatch()
			if n >= MAX_STEPS_PER_FRAME:
				acc = 0.0
		view.advance(delta * speed)
	elif mode == "menu":
		view.advance(delta)
	_dispatch()
	if mode != "menu":
		hud.refresh(battle)
	if mode == "battle" and (battle.phase == "won" or battle.phase == "lost") and not result_shown:
		result_shown = true
		view.selected = -1
		view.rally_mode = false
		if recorder != null:
			recorder.finish()
		hud.show_result(battle)


func _dispatch() -> void:
	var ev: Array = battle.drain_events()
	if ev.is_empty():
		return
	if recorder != null:
		recorder.feed(ev)
	view.on_events(ev)
	for l in listeners:
		l.call(ev)


func _report(r: Dictionary) -> void:
	if not r.ok:
		hud.flash_message(r.reason)
	_dispatch()


# ---------------------------------------------------------------- příkazy z UI

func cmd_start_wave() -> void:
	_report(battle.start_wave())


func cmd_build(type: String) -> void:
	if view.selected >= 0:
		_report(battle.build(view.selected, type))
		view.hover_build = ""


func cmd_upgrade() -> void:
	if view.selected >= 0:
		_report(battle.upgrade(view.selected))


func cmd_sell() -> void:
	if view.selected >= 0:
		_report(battle.sell(view.selected))


func cmd_priority(p: String) -> void:
	if view.selected >= 0:
		_report(battle.set_priority(view.selected, p))


func begin_rally() -> void:
	if battle.paused:
		hud.flash_message("Pauza")
		return
	view.rally_mode = true
	view.rally_preview = {}


func toggle_speed() -> void:
	speed = 2 if speed == 1 else 1


func toggle_pause() -> void:
	if battle.phase == "won" or battle.phase == "lost":
		return
	_report(battle.set_paused(not battle.paused))


func toggle_debug() -> void:
	view.debug = not view.debug


func open_pause_menu() -> void:
	if battle.phase == "won" or battle.phase == "lost":
		return
	if not battle.paused:
		battle.set_paused(true)
		_dispatch()
	hud.show_pause_menu()


func close_pause_menu() -> void:
	hud.clear_overlay()
	if battle.paused:
		battle.set_paused(false)
		_dispatch()


func _running() -> bool:
	return mode == "battle" and battle.phase != "won" and battle.phase != "lost"


func ask_restart() -> void:
	if _running():
		hud.confirm("Restartovat bitvu?", func(): restart(true), func(): hud.show_pause_menu())
	else:
		restart(false)


func ask_menu() -> void:
	if _running():
		hud.confirm("Zpět na výběr obtížnosti?", func(): to_menu(true), func(): hud.show_pause_menu())
	else:
		to_menu(false)


func _abandon() -> void:
	if recorder != null and not recorder.finished:
		battle._log("restart", -1, "", null, true, "")
		_dispatch()
		recorder.finish("abandoned")


## Restart zachová obtížnost a zdroj dat, vrátí 1× a vyčistí střely, vazby i časovače.
func restart(abandon: bool) -> void:
	if abandon or not result_shown:
		_abandon()
	if mode == "preview":
		start_preview()
	elif mode == "stress":
		start_stress()
	else:
		start_game()


func to_menu(abandon: bool) -> void:
	if abandon or not result_shown:
		_abandon()
	battle = null
	recorder = null
	show_menu()


# ---------------------------------------------------------------- vstup

func _slot_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in battle.slots.size():
		var s: Dictionary = battle.slots[i]
		var built: bool = s.tower_id >= 0
		var r := Rect2(s.pos.x - 66, s.pos.y - (160 if built else 44), 132, (190 if built else 80))
		if r.has_point(p):
			var d: float = p.distance_to(s.pos)
			if d < best_d:
				best_d = d
				best = i
	return best


func _unhandled_input(ev: InputEvent) -> void:
	if battle == null or mode == "menu":
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE:
				if hud.has_overlay():
					if not result_shown:
						close_pause_menu()
				elif view.rally_mode:
					view.rally_mode = false
				elif view.selected >= 0:
					view.selected = -1
				else:
					open_pause_menu()
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				if not hud.has_overlay():
					toggle_pause()
				get_viewport().set_input_as_handled()
			KEY_F3:
				toggle_debug()
		return
	if hud.has_overlay():
		return
	if not ev is InputEventMouse:
		return
	# poloha v herních souřadnicích 1920×1080 i při jiné velikosti okna
	var p: Vector2 = view.make_input_local(ev).position
	if ev is InputEventMouseMotion:
		view.hover_slot = _slot_at(p)
		if view.rally_mode and view.selected >= 0:
			view.rally_preview = battle.rally_preview(view.selected, p)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			if view.rally_mode:
				view.rally_mode = false
			else:
				view.selected = -1
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if view.rally_mode and view.selected >= 0:
				var r: Dictionary = battle.set_rally(view.selected, p)
				_report(r)
				if r.ok:
					view.rally_mode = false
				return
			view.selected = _slot_at(p)
			view.hover_build = ""


# ---------------------------------------------------------------- měření a podklady

func export_measurements() -> void:
	if runs.is_empty():
		menu_status.text = "Zatím není odehraná žádná partie."
		return
	for r in runs:
		if not r.finished:
			r.finish("abandoned")
	var res: Dictionary = Report.write(runs, {"suite": "human", "requested": runs.size(), "not_run": 0,
		"auto_mode": false}, {"rozdily.md": "# Rozdíly\n\nLidské partie se s historickým simulátorem nesrovnávají.\n"},
		Report.archive_name("-hra"))
	menu_status.text = ("Uloženo: " + res.abs) if res.ok else ("Chyba: " + res.error)


func open_reports() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reports"))
	OS.shell_open(ProjectSettings.globalize_path("user://reports"))


func export_missing_art() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reports"))
	var f := FileAccess.open("user://reports/chybejici_grafika.csv", FileAccess.WRITE)
	if f == null:
		menu_status.text = "Nelze zapsat seznam grafiky."
		return
	f.store_string(art.requirements_csv())
	f.close()
	menu_status.text = "Chybí %d grafických ID. Seznam: %s" % [art.missing_ids().size(), ProjectSettings.globalize_path("user://reports/chybejici_grafika.csv")]
