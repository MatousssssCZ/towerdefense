extends CanvasLayer
## České UI: horní lišta, náhled vlny, kruhové menu stavby, nápověda, výběr obtížnosti, souhrn.

const Cfg = preload("res://scripts/config.gd")

var game
var root: Control
var lbl_gold: Label
var lbl_lives: Label
var lbl_wave: Label
var btn_pause: Button
var btn_speed: Button
var btn_fire: Button
var btn_wave: Button
var btn_help: Button
var btn_restart: Button
var lbl_preview: Label
var lbl_hint: Label
var lbl_toast: Label
var toast_t := 0.0
var menu: Control
var menu_buttons: Array = []     # [Button, cena] pro obnovu dostupnosti
var menu_site := -1
var tip: PanelContainer
var tip_lbl: Label
var ov_diff: Control
var ov_help: Control
var ov_end: Control
var end_title: Label
var end_text: Label
var help_seen := false


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top()
	_build_bottom()
	_build_tip()
	_build_difficulty()
	_build_help()
	_build_end()


# ---------------------------------------------------------------- stavební bloky

func _style(bg: Color, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	if border.a > 0:
		s.border_color = border
		s.set_border_width_all(2)
	return s


func _label(text := "", size := 16) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, cb: Callable, size := 15) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b


func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(Color(0.12, 0.1, 0.08, 0.93)))
	bar.position = Vector2.ZERO
	bar.custom_minimum_size = Vector2(1280, 42)
	bar.size = Vector2(1280, 42)
	root.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	bar.add_child(hb)
	lbl_gold = _label("", 18)
	lbl_gold.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	lbl_lives = _label("", 18)
	lbl_lives.add_theme_color_override("font_color", Color(1, 0.5, 0.45))
	lbl_wave = _label("", 18)
	hb.add_child(lbl_gold)
	hb.add_child(lbl_lives)
	hb.add_child(lbl_wave)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(spacer)
	btn_pause = _button("Pauza", func(): game.set_paused(not game.paused))
	btn_speed = _button("Rychlost 1×", func(): game.toggle_speed())
	btn_fire = _button("Ohnivý úder", func():
		if game.mode == "fire":
			game.cancel()
		else:
			game.enter_mode("fire"))
	btn_wave = _button("Spustit vlnu 1", func(): game.start_wave())
	btn_help = _button("?", func(): show_help())
	btn_restart = _button("Restart", func(): game.reset_to_menu())
	for b in [btn_pause, btn_speed, btn_fire, btn_wave, btn_help, btn_restart]:
		hb.add_child(b)
	btn_wave.add_theme_color_override("font_color", Color(0.6, 1, 0.6))
	btn_fire.add_theme_color_override("font_color", Color(1, 0.6, 0.3))

	var pv := PanelContainer.new()
	pv.add_theme_stylebox_override("panel", _style(Color(0.1, 0.08, 0.06, 0.75)))
	pv.position = Vector2(6, 46)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pv)
	lbl_preview = _label("", 14)
	pv.add_child(lbl_preview)


func _build_bottom() -> void:
	lbl_hint = _label("", 14)
	lbl_hint.position = Vector2(0, 694)
	lbl_hint.size = Vector2(1280, 24)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl_hint.add_theme_constant_override("outline_size", 4)
	root.add_child(lbl_hint)
	lbl_toast = _label("", 20)
	lbl_toast.position = Vector2(0, 640)
	lbl_toast.size = Vector2(1280, 30)
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	lbl_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl_toast.add_theme_constant_override("outline_size", 6)
	root.add_child(lbl_toast)


func _build_tip() -> void:
	tip = PanelContainer.new()
	tip.add_theme_stylebox_override("panel", _style(Color(0.08, 0.08, 0.1, 0.95), Color(0.8, 0.7, 0.4)))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	tip_lbl = _label("", 14)
	tip.add_child(tip_lbl)
	root.add_child(tip)


func _overlay(width: int) -> Array:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(cc)
	var panel := PanelContainer.new()
	var st := _style(Color(0.16, 0.13, 0.1, 0.98), Color(0.8, 0.65, 0.35))
	st.content_margin_left = 24
	st.content_margin_right = 24
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(width, 0)
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	dim.visible = false
	return [dim, vb]


func _build_difficulty() -> void:
	var o := _overlay(620)
	ov_diff = o[0]
	var vb: VBoxContainer = o[1]
	var t := _label("Pohraniční vesnice", 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := _label("Ubraň bránu před osmi vlnami. Zvol obtížnost (změna = nová hra):", 16)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(s)
	var B: Dictionary = Cfg.balance()
	for d in Cfg.DIFF_ORDER:
		var dc: Dictionary = B["difficulty"][d]
		var txt := "%s – životy nepřátel ×%s, jejich poškození vojákům ×%s" % [Cfg.DIFF_NAMES[d], Cfg.num(dc["hp"]), Cfg.num(dc["damage"])]
		var b := _button(txt, func(): game.start_game(d), 17)
		b.custom_minimum_size = Vector2(0, 44)
		if d == "normalni":
			b.text += "  (doporučeno)"
		vb.add_child(b)
	var ed := _button("Editor mapy (stavební místa a trasa)", func(): game.get_tree().change_scene_to_file("res://scenes/editor.tscn"), 15)
	vb.add_child(ed)
	if Cfg.has_user_map():
		var note := _label("Hraje se tvoje upravená mapa z editoru.", 13)
		note.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
		vb.add_child(note)


func _build_help() -> void:
	var o := _overlay(700)
	ov_help = o[0]
	ov_help.color = Color(0, 0, 0, 0.45)
	var vb: VBoxContainer = o[1]
	var t := _label("Jak hrát", 26)
	vb.add_child(t)
	var B: Dictionary = Cfg.balance()
	var txt := "• Stavba: klikni na volné stavební místo – pískový ovál (je jich %d). Kolem něj se objeví 4 budovy s cenou – najetím myši uvidíš popis a dosah, kliknutím hned koupíš.\n" % Cfg.map()["sites"].size()
	txt += "• Každé místo pojme jednu budovu. Budovy nejde přesouvat, ale jdou kdykoli prodat (i v pauze). Nepoužitá budova vrátí vše, použitá %d %%.\n" % int(round(float(B["used_sell_fraction"]) * 100))
	txt += "• Kasárna: vojáci stojí u modré vlajky a každý zadrží jednoho nepřítele – ostatní projdou. Vlajku přesuneš kliknutím na ni (nebo přes menu kasáren) a pak kliknutím v dosahu.\n"
	txt += "• Vlny spouštíš sám tlačítkem „Spustit vlnu“ (Enter). Příprava není časově omezená; vlevo nahoře vidíš složení další vlny.\n"
	txt += "• Ohnivý úder (F): jednou za vlnu, klikni na cestu. Pravé tlačítko nebo Esc zruší.\n"
	txt += "• Mezerník = pauza (stavět jde i v pauze), Tab = rychlost 1×/2×. Za zabití i dokončenou vlnu (+%d zl) dostaneš zlato." % int(B["wave_reward"])
	var l := _label(txt, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(650, 0)
	vb.add_child(l)
	var b := _button("Rozumím", func(): hide_help(), 18)
	b.focus_mode = Control.FOCUS_ALL
	vb.add_child(b)


func _build_end() -> void:
	var o := _overlay(720)
	ov_end = o[0]
	var vb: VBoxContainer = o[1]
	end_title = _label("", 30)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(end_title)
	end_text = _label("", 15)
	end_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_text.custom_minimum_size = Vector2(670, 0)
	vb.add_child(end_text)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	hb.add_child(_button("Znovu (stejná obtížnost)", func(): game.start_game(game.difficulty), 17))
	hb.add_child(_button("Nová hra – výběr obtížnosti", func(): game.reset_to_menu(), 17))


# ---------------------------------------------------------------- stavy

func show_difficulty_select() -> void:
	close_menu()
	ov_end.visible = false
	ov_help.visible = false
	ov_diff.visible = true


func on_game_started() -> void:
	ov_diff.visible = false
	ov_end.visible = false
	close_menu()
	if not help_seen:
		show_help()


func show_help() -> void:
	ov_help.visible = true


func hide_help() -> void:
	ov_help.visible = false
	help_seen = true


func show_end(won: bool, text: String) -> void:
	end_title.text = "Vítězství! Vesnice je v bezpečí." if won else "Prohra – nepřátelé prolomili bránu."
	end_title.add_theme_color_override("font_color", Color(0.6, 1, 0.6) if won else Color(1, 0.5, 0.45))
	end_text.text = text
	ov_end.visible = true


func toast(text: String) -> void:
	lbl_toast.text = text
	toast_t = 2.5


func _process(delta: float) -> void:
	if game == null:
		return
	toast_t -= delta
	lbl_toast.visible = toast_t > 0.0
	lbl_gold.text = "Zlato: %d" % game.gold
	lbl_lives.text = "Životy: %d" % game.lives
	lbl_wave.text = "Vlna: %d / %d" % [game.wave_index, game.total_waves()]
	btn_pause.text = "Pokračovat" if game.paused else "Pauza"
	btn_speed.text = "Rychlost %d×" % game.speed
	btn_fire.disabled = not game.fire_strike_ready
	if game.mode == "fire":
		btn_fire.text = "Zrušit úder"
	elif game.fire_strike_ready or not game.wave_active:
		btn_fire.text = "Ohnivý úder"
	else:
		btn_fire.text = "Úder použit"
	if game.wave_active:
		btn_wave.text = "Vlna %d běží..." % game.wave_index
		btn_wave.disabled = true
	elif game.wave_index >= game.total_waves():
		btn_wave.text = "Všechny vlny"
		btn_wave.disabled = true
	else:
		btn_wave.text = "Spustit vlnu %d" % (game.wave_index + 1)
		btn_wave.disabled = not game.can_start_wave()
	var pv: String = game.next_wave_preview()
	if game.wave_active:
		var left: int = game.spawn_events.size() + game.enemies.size()
		lbl_preview.text = "Vlna %d: zbývá %d nepřátel" % [game.wave_index, left]
		if pv != "":
			lbl_preview.text += "   |   Další vlna %d: %s" % [game.wave_index + 1, pv]
	elif pv != "":
		lbl_preview.text = "Další vlna %d: %s" % [game.wave_index + 1, pv]
	else:
		lbl_preview.text = "Žádné další vlny"
	lbl_hint.text = _hint()
	for mb in menu_buttons:
		if mb[1] > 0:
			mb[0].disabled = game.gold < mb[1]


func _hint() -> String:
	if game.phase != game.Phase.PLAY:
		return ""
	if game.mode == "fire":
		return "Ohnivý úder: klikni na cestu. Pravé tlačítko / Esc = zrušit."
	if game.mode == "rally":
		return "Klikni, kam mají vojáci jít (v kruhu dosahu kasáren). Pravé tlačítko = zrušit."
	var t := "Klikni na volné stavební místo (pískový ovál) a postav budovu."
	if game.paused:
		t = "PAUZA – boj stojí, stavět a prodávat můžeš dál. Mezerník = pokračovat."
	return t


# ---------------------------------------------------------------- kruhové menu

func close_menu() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	menu_buttons.clear()
	menu_site = -1
	_hide_tip()
	if game != null:
		game.clear_preview()


func _menu_button(text: String, center: Vector2, cb: Callable, cost := 0) -> Button:
	var b := _button(text, cb, 13)
	var sz := Vector2(100, 42)
	b.custom_minimum_size = sz
	b.size = sz
	var p := center - sz / 2
	p.x = clampf(p.x, 2, 1280 - sz.x - 2)
	p.y = clampf(p.y, 44, 720 - sz.y - 2)
	b.position = p
	menu.add_child(b)
	menu_buttons.append([b, cost])
	return b


func open_site_menu(site: int) -> void:
	close_menu()
	menu_site = site
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	root.move_child(tip, -1)
	var c: Vector2 = game.sites[site]
	var offs := [Vector2(-58, -42), Vector2(58, -42), Vector2(-58, 42), Vector2(58, 42)]
	if c.y < 112:   # u horní lišty: tlačítka do stran a dolů
		offs = [Vector2(-112, -6), Vector2(112, -6), Vector2(-58, 52), Vector2(58, 52)]
	if not game.buildings.has(site):
		for i in Cfg.BUILDING_ORDER.size():
			var t: String = Cfg.BUILDING_ORDER[i]
			var cost := int(game.B["buildings"][t]["cost"])
			var b := _menu_button("%s\n%d zl" % [Cfg.SHORT[t], cost], c + offs[i], func():
				if game.build(site, t):
					game.select_site(-1), cost)
			b.disabled = game.gold < cost
			var rr: float = float(game.B["buildings"][t]["rally_range"]) if t == "kasarna" else float(game.B["buildings"][t]["range"])
			b.mouse_entered.connect(func():
				_show_tip(Cfg.describe(t) + ("" if game.gold >= cost else "\nNedostatek zlata."), c)
				game.set_preview(c, rr))
			b.mouse_exited.connect(func():
				_hide_tip()
				game.clear_preview())
	else:
		var bld = game.buildings[site]
		var info := "%s\nCelková investice: %d zl\n%s\nProdej teď vrátí %d zl." % [Cfg.NAMES[bld.type], bld.invested, "Použitá (útočila/blokovala)." if bld.used else "Zatím nepoužitá – vrátí vše.", bld.sell_value()]
		var sb := _menu_button("Prodat\n+%d zl" % bld.sell_value(), c + offs[2], func():
			game.sell(site)
			game.select_site(-1))
		sb.mouse_entered.connect(func(): _show_tip(info, c))
		sb.mouse_exited.connect(func(): _hide_tip())
		if bld.type == "kasarna":
			var fb := _menu_button("Přesunout\nvlajku", c + offs[0], func(): game.enter_mode("rally"))
			fb.mouse_entered.connect(func(): _show_tip("Klikni pak na místo v kruhu dosahu.\nVojáci tam dojdou, padlí vstanou u kasáren a jdou na nové místo.", c))
			fb.mouse_exited.connect(func(): _hide_tip())
		else:
			var lbl := "Cíl: první" if bld.targeting == "first" else "Cíl: nejsilnější"
			var tb := _menu_button(lbl, c + offs[0], func():
				game.toggle_targeting(site)
				open_site_menu(site))
			tb.mouse_entered.connect(func(): _show_tip("Přepne cíl střelby:\n• první = nejblíž bráně (výchozí)\n• nejsilnější = nejvyšší max. zdraví", c))
			tb.mouse_exited.connect(func(): _hide_tip())
		var xb := _menu_button("Zavřít", c + offs[1], func(): game.select_site(-1))
		xb.mouse_entered.connect(func(): _show_tip(info, c))
		xb.mouse_exited.connect(func(): _hide_tip())


func _show_tip(text: String, near: Vector2) -> void:
	tip_lbl.text = text
	tip.visible = true
	tip.reset_size()
	var sz := tip.get_combined_minimum_size()
	var p := near + Vector2(172, -sz.y / 2)
	if p.x + sz.x > 1276:
		p.x = near.x - 172 - sz.x
	p.y = clampf(p.y, 46, 716 - sz.y)
	tip.position = p


func _hide_tip() -> void:
	if tip != null:
		tip.visible = false
