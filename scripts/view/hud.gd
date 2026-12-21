extends CanvasLayer
## Rozhraní v samostatné vrstvě: horní panel (≤102 px) se životy, zlatem, vlnou,
## rychlostí a pauzou; dolní panel 132 px s kontextovým ovládáním; překryvy pauzy,
## potvrzení a výsledku. Panely pohlcují kliknutí, takže pod nimi mapa nereaguje.

const Fig = preload("res://scripts/view/figures.gd")

const NAMES := {"archer": "Střelecká věž", "mage": "Mág", "catapult": "Katapult", "barracks": "Kasárna"}
const ENEMY_NAMES := {"bandit": "bandita", "wolf": "vlk", "armored": "obrněnec"}
const PRIO_NAMES := {"first": "První", "last": "Poslední", "strongest": "Nejsilnější", "nearest": "Nejbližší"}
const ROMAN := ["", "I", "II", "III"]
const BUILD_ORDER := ["archer", "mage", "catapult", "barracks"]

var main                  # řídicí skript (main.gd)
var theme_ui: Theme

var top: Panel
var bottom: Panel
var lbl_lives: Label
var lbl_gold: Label
var lbl_wave: Label
var lbl_info: Label
var lbl_warn: Label
var btn_speed: Button
var btn_pause: Button
var btn_menu: Button
var btn_start: Button
var lbl_next: Label

var ctx_hint: Label
var ctx_title: Label
var ctx_stats: Label
var build_box: HBoxContainer
var build_btns := {}
var prio_box: HBoxContainer
var prio_btns := {}
var btn_upgrade: Button
var btn_sell: Button
var btn_rally: Button
var lbl_msg: Label
var msg_until := 0.0

var overlay: Control      # pauza / potvrzení / výsledek
var sel_box: StyleBox     # vybraná priorita (bw_selected – modrá, světlé písmo)
var sel_font := Fig.INKOUST
var paused_tag: Label
var _dialog_icon := ""


func _ready() -> void:
	layer = 10
	theme_ui = make_theme()
	sel_box = ui_box("bw_selected", null)
	if sel_box != null:
		sel_font = Fig.SMETANA
	else:
		sel_box = theme_ui.get_stylebox("pressed", "Button")
	_build_top()
	_build_bottom()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.theme = theme_ui
	add_child(overlay)


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 26
	var mk := func(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(bw)
		s.set_corner_radius_all(8)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		return s
	th.set_stylebox("normal", "Button", ui_box("bw_button", mk.call(Fig.SMETANA, Fig.INKOUST, 3)))
	th.set_stylebox("hover", "Button", ui_box("bw_hover", mk.call(Fig.SMETANA.lightened(0.4), Fig.MED.darkened(0.2), 3)))
	th.set_stylebox("pressed", "Button", ui_box("bw_hover", mk.call(Fig.MED, Fig.INKOUST, 3)))
	th.set_stylebox("disabled", "Button", ui_box("bw_disabled", mk.call(Color8(205, 190, 160), Color8(140, 125, 105), 2)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Fig.INKOUST)
	th.set_color("font_hover_color", "Button", Fig.INKOUST)
	th.set_color("font_pressed_color", "Button", Fig.INKOUST)
	th.set_color("font_disabled_color", "Button", Color8(120, 105, 90))
	th.set_color("font_color", "Label", Fig.INKOUST)
	th.set_stylebox("panel", "Panel", mk.call(Color8(236, 214, 165), Fig.INKOUST, 4))
	var pc := ui_box("bw_panel", mk.call(Fig.SMETANA, Fig.INKOUST, 4))
	if pc is StyleBoxTexture:
		pc.content_margin_left = 40
		pc.content_margin_right = 40
		pc.content_margin_top = 32
		pc.content_margin_bottom = 32
	th.set_stylebox("panel", "PanelContainer", pc)
	return th


## Textura UI z balíčku G (res://art/ui) jako devítidílný rám s okraji 16 px;
## když chybí, vrátí se náhradní plochý styl.
static func ui_box(id: String, fallback: StyleBox) -> StyleBox:
	var tex := ui_tex(id)
	if tex == null:
		return fallback
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = 16
	s.texture_margin_right = 16
	s.texture_margin_top = 16
	s.texture_margin_bottom = 16
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func ui_tex(id: String) -> Texture2D:
	return ui_tex_path("res://art/ui/%s.png" % id)


static func ui_tex_path(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Texture2D:
			return r
	return null


## Ikona bw_icon_* do tlačítka nebo popisku (64 px výšky panelu → 40 px ikona).
func _icon(id: String) -> Texture2D:
	return ui_tex("bw_icon_" + id)


func _icon_label(parent: Node, icon: String, text: String, size: int, col: Color) -> Label:
	var tex := _icon(icon)
	if tex != null:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		parent.add_child(box)
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(48, 48)
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
		return _label(box, text, size, col)
	return _label(parent, text, size, col)


func _label(parent: Node, text := "", size := 26, col := Fig.INKOUST) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _build_top() -> void:
	top = Panel.new()
	top.theme = theme_ui
	top.position = Vector2(0, 0)
	top.size = Vector2(1920, 96)
	top.add_theme_stylebox_override("panel", ui_box("bw_hud", theme_ui.get_stylebox("panel", "Panel")))
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(top)
	var row := HBoxContainer.new()
	row.position = Vector2(24, 12)
	row.size = Vector2(1872, 72)
	row.add_theme_constant_override("separation", 28)
	top.add_child(row)
	lbl_lives = _icon_label(row, "heart", "Životy 20", 38, Fig.CIHLOVA)
	lbl_gold = _icon_label(row, "coin", "Zlato 300", 38, Fig.KASTAN)
	lbl_wave = _icon_label(row, "wave", "Vlna 0 / 10", 38, Fig.INKOUST)
	lbl_info = _label(row, "", 24, Fig.INKOUST.lightened(0.3))
	lbl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_info.clip_text = true   # dlouhý popisek nesmí vytlačit tlačítka z panelu
	lbl_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for l in [lbl_lives, lbl_gold, lbl_wave]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
	paused_tag = _label(row, "", 34, Fig.CIHLOVA)
	paused_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	btn_speed = _button(row, "Rychlost 1×", func(): main.toggle_speed(), 28)
	btn_pause = _button(row, "Pauza", func(): main.toggle_pause(), 28)
	btn_menu = _button(row, "Menu", func(): main.open_pause_menu(), 28)
	btn_speed.icon = _icon("speed")
	btn_pause.icon = _icon("pause")
	btn_menu.icon = _icon("menu")
	for b in [btn_speed, btn_pause, btn_menu]:
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 40)
	lbl_warn = Label.new()
	lbl_warn.position = Vector2(24, 100)
	lbl_warn.add_theme_font_size_override("font_size", 24)
	lbl_warn.add_theme_color_override("font_color", Color.WHITE)
	lbl_warn.add_theme_color_override("font_outline_color", Fig.CIHLOVA)
	lbl_warn.add_theme_constant_override("outline_size", 8)
	lbl_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl_warn)


func _build_bottom() -> void:
	bottom = Panel.new()
	bottom.theme = theme_ui
	bottom.position = Vector2(0, 948)
	bottom.size = Vector2(1920, 132)
	bottom.add_theme_stylebox_override("panel", ui_box("bw_bar_bottom", theme_ui.get_stylebox("panel", "Panel")))
	bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bottom)
	# kontextová část
	var col := VBoxContainer.new()
	col.position = Vector2(20, 8)
	col.size = Vector2(1440, 116)
	col.add_theme_constant_override("separation", 2)
	bottom.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	col.add_child(head)
	ctx_title = _label(head, "", 28)
	ctx_stats = _label(head, "", 22, Fig.INKOUST.lightened(0.25))
	ctx_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ctx_hint = _label(col, "", 24)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	build_box = HBoxContainer.new()
	build_box.add_theme_constant_override("separation", 14)
	row.add_child(build_box)
	for t in BUILD_ORDER:
		var b := _button(build_box, "", func(): main.cmd_build(t), 22)
		b.custom_minimum_size = Vector2(300, 64)
		b.icon = ui_tex_path("res://art/towers/bw_%s_t1.png" % t)
		b.add_theme_constant_override("icon_max_width", 56)
		b.mouse_entered.connect(func(): main.view.hover_build = t)
		b.mouse_exited.connect(func(): main.view.hover_build = "")
		build_btns[t] = b
	prio_box = HBoxContainer.new()
	prio_box.add_theme_constant_override("separation", 6)
	row.add_child(prio_box)
	_label(prio_box, "Cíl:", 22).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for p in PRIO_NAMES:
		var b := _button(prio_box, PRIO_NAMES[p], func(): main.cmd_priority(p), 22)
		b.custom_minimum_size = Vector2(0, 64)
		prio_btns[p] = b
	btn_rally = _button(row, "Přesunout stanoviště", func(): main.begin_rally(), 22)
	btn_upgrade = _button(row, "", func(): main.cmd_upgrade(), 22)
	btn_sell = _button(row, "", func(): main.cmd_sell(), 22)
	for b in [btn_rally, btn_upgrade, btn_sell]:
		b.custom_minimum_size = Vector2(0, 64)
		b.add_theme_constant_override("icon_max_width", 36)
	btn_rally.icon = _icon("rally")
	btn_upgrade.icon = _icon("upgrade")
	btn_sell.icon = _icon("sell")
	# prodej = nevratná akce: červené tlačítko se světlým písmem
	var danger := ui_box("bw_danger", null)
	if danger != null:
		btn_sell.add_theme_stylebox_override("normal", danger)
		btn_sell.add_theme_stylebox_override("hover", danger)
		btn_sell.add_theme_color_override("font_color", Fig.SMETANA)
		btn_sell.add_theme_color_override("font_hover_color", Color.WHITE)
	# start vlny
	var right := VBoxContainer.new()
	right.position = Vector2(1480, 8)
	right.size = Vector2(420, 116)
	bottom.add_child(right)
	btn_start = _button(right, "Spustit vlnu 1", func(): main.cmd_start_wave(), 32)
	btn_start.custom_minimum_size = Vector2(420, 70)
	lbl_next = _label(right, "", 20)
	lbl_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_next.custom_minimum_size = Vector2(420, 0)
	lbl_msg = Label.new()
	lbl_msg.position = Vector2(20, 900)
	lbl_msg.add_theme_font_size_override("font_size", 28)
	lbl_msg.add_theme_color_override("font_color", Color.WHITE)
	lbl_msg.add_theme_color_override("font_outline_color", Fig.INKOUST)
	lbl_msg.add_theme_constant_override("outline_size", 8)
	lbl_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl_msg)


func flash_message(text: String) -> void:
	lbl_msg.text = text
	msg_until = Time.get_ticks_msec() / 1000.0 + 2.5


static func secs(steps: int) -> String:
	return ("%.2f" % (steps / 60.0)).replace(".", ",").trim_suffix("0").trim_suffix(",0")


static func fmt(v: float) -> String:
	var s := ("%.2f" % v).rstrip("0").rstrip(".")
	return s.replace(".", ",")


func wave_text(b, n: int) -> String:
	if n < 1 or n > b.total_waves:
		return ""
	var parts := PackedStringArray()
	for g in b.B.waves[n - 1]:
		parts.append("%d× %s" % [int(g.count), ENEMY_NAMES.get(g.enemy, g.enemy)])
	return "Vlna %d: %s" % [n, ", ".join(parts)]


## Obnova textů a dostupnosti ovládání (volá se každý snímek).
func refresh(b) -> void:
	if b == null:
		return
	var locked: bool = b.paused or b.phase == "won" or b.phase == "lost"
	lbl_lives.text = "Životy %d" % b.lives
	lbl_gold.text = "Zlato %d" % b.gold
	lbl_wave.text = "Vlna %d / %d" % [b.wave, b.total_waves]
	var diff_name: String = {"easy": "Lehká", "normal": "Normální", "hard": "Těžká"}[b.difficulty]
	lbl_info.text = "%s · HP %s%s" % [diff_name, b.actual_profile, " · náhled (mimo měření)" if b.sandbox else ""]
	lbl_warn.text = ("Pozor: " + b.profile_warning) if b.profile_warning != "" else ""
	paused_tag.text = "PAUZA" if b.paused else ""
	btn_speed.text = "Rychlost %d×" % main.speed
	btn_pause.text = "Pokračovat" if b.paused else "Pauza"
	var pic := _icon("play" if b.paused else "pause")
	if btn_pause.icon != pic:
		btn_pause.icon = pic
	# start vlny: jediný příkaz v přípravě
	if b.phase == "prep":
		btn_start.text = "Spustit vlnu %d" % (b.wave + 1)
		btn_start.disabled = b.paused
		lbl_next.text = wave_text(b, b.wave + 1)
	elif b.phase == "wave":
		btn_start.text = "Vlna %d běží" % b.wave
		btn_start.disabled = true
		lbl_next.text = "Zbývá příchodů %d, na mapě %d" % [b.scheduled_remaining(), b.alive_count()]
	else:
		btn_start.text = "Konec bitvy"
		btn_start.disabled = true
		lbl_next.text = ""
	if Time.get_ticks_msec() / 1000.0 > msg_until:
		lbl_msg.text = ""
	_refresh_context(b, locked)


func _refresh_context(b, locked: bool) -> void:
	var show := {}
	_ctx(b, locked, show)
	# viditelnost měň jen při změně: skrytí prvku pod myší by zrušilo rozpracovaný klik
	for c in [build_box, prio_box, btn_upgrade, btn_sell, btn_rally, ctx_hint]:
		var v: bool = show.get(c, false)
		if c.visible != v:
			c.visible = v


func _ctx(b, locked: bool, show: Dictionary) -> void:
	var sel: int = main.view.selected
	var lock_reason := "Pauza – lze jen číst" if b.paused else ("Bitva skončila" if locked else "")
	show[ctx_hint] = true
	if sel < 0:
		ctx_title.text = "Bramblewatch – U jabloně"
		ctx_stats.text = ""
		ctx_hint.text = lock_reason if lock_reason != "" else "Klikni na volnou parcelu s kolíky a postav obranu. Mezerník = pauza, Esc = menu, pravé tlačítko = zavřít."
		return
	var slot: Dictionary = b.slots[sel]
	var t = b.slot_tower(sel)
	if main.view.rally_mode:
		ctx_title.text = "Kasárna %s – nové stanoviště" % slot.id
		ctx_stats.text = ""
		var pv: Dictionary = main.view.rally_preview
		ctx_hint.text = "Klikni na cestu do %d px od kasáren. Pravé tlačítko nebo Esc = zrušit.%s" % [int(b.B.towers.barracks.range_px), ("  (" + pv.reason + ")") if not pv.is_empty() and not pv.ok else ""]
		return
	if t == null:
		ctx_title.text = "Parcela %s – volná" % slot.id
		ctx_stats.text = ""
		ctx_stats.text = lock_reason if lock_reason != "" else "Vyber stavbu. Najetím myši se ukáže dosah."
		show[ctx_hint] = false
		show[build_box] = true
		for type in BUILD_ORDER:
			var td: Dictionary = b.B.towers[type]
			var cost := int(td.cost[0])
			var btn: Button = build_btns[type]
			var reason := lock_reason
			if reason == "" and b.gold < cost:
				reason = "chybí %d zl." % (cost - b.gold)
			btn.text = "%s – %d zl.\n%s" % [NAMES[type], cost, ("dosah %d px" % int(td.range_px)) if reason == "" else reason]
			btn.disabled = reason != ""
		return
	var td: Dictionary = b.B.towers[t.type]
	ctx_title.text = "%s %s · parcela %s" % [NAMES[t.type], ROMAN[t.level], slot.id]
	var dmg := int(td.damage[t.level - 1])
	if t.type == "barracks":
		var gs := PackedStringArray()
		for g in t.soldiers:
			if g.state == "dead":
				gs.append("padlý (%s s)" % fmt(maxf(0.0, (g.respawn_at - b.tick) / 60.0)))
			else:
				gs.append("%d/%d HP" % [g.hp, g.max_hp])
		ctx_stats.text = "úder %d / %s s · do %d px · vloženo %d zl. · vojáci: %s" % [dmg, fmt(float(td.interval)), int(td.range_px), t.invested, ", ".join(gs)]
		show[btn_rally] = true
		btn_rally.disabled = lock_reason != ""
	else:
		var extra := ""
		if t.type == "mage":
			extra = " · ignoruje zbroj"
		elif t.type == "catapult":
			extra = " · plošně %d px" % int(td.blast_px)
		ctx_stats.text = "poškození %d · interval %s s · dosah %d px%s · vloženo %d zl." % [dmg, fmt(float(td.interval)), int(td.range_px), extra, t.invested]
		show[prio_box] = true
		for p in prio_btns:
			var pb: Button = prio_btns[p]
			if t.priority == p:
				pb.add_theme_stylebox_override("normal", sel_box)
				pb.add_theme_stylebox_override("disabled", sel_box)
				pb.add_theme_stylebox_override("hover", sel_box)
				pb.add_theme_color_override("font_color", sel_font)
				pb.add_theme_color_override("font_hover_color", sel_font)
				pb.add_theme_color_override("font_disabled_color", sel_font)
			else:
				for st in ["normal", "disabled", "hover"]:
					pb.remove_theme_stylebox_override(st)
				for fc in ["font_color", "font_hover_color", "font_disabled_color"]:
					pb.remove_theme_color_override(fc)
			pb.disabled = lock_reason != ""
	show[ctx_hint] = false
	if lock_reason != "":
		ctx_stats.text = lock_reason + " · " + ctx_stats.text
	show[btn_upgrade] = true
	if t.level >= 3:
		btn_upgrade.text = "Nejvyšší stupeň"
		btn_upgrade.disabled = true
	else:
		var cost := int(td.cost[t.level])
		var r := lock_reason
		if r == "" and b.gold < cost:
			r = "chybí %d zl." % (cost - b.gold)
		btn_upgrade.text = "Vylepšit na %s – %d zl.%s" % [ROMAN[t.level + 1], cost, ("\n" + r) if r != "" else ""]
		btn_upgrade.disabled = r != ""
	show[btn_sell] = true
	btn_sell.text = "Prodat za %d zl." % b.refund_for(t.invested)
	btn_sell.disabled = lock_reason != ""


# ---------------------------------------------------------------- překryvy

func clear_overlay() -> void:
	for c in overlay.get_children():
		c.queue_free()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func has_overlay() -> bool:
	for c in overlay.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


func _dialog(title: String, lines: String, buttons: Array) -> void:
	clear_overlay()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var box := PanelContainer.new()
	box.theme = theme_ui
	overlay.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	box.add_child(v)
	if _dialog_icon != "" and _icon(_dialog_icon) != null:
		var ic := TextureRect.new()
		ic.texture = _icon(_dialog_icon)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(0, 96)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
	_dialog_icon = ""
	var t := _label(v, title, 52)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if lines != "":
		var l := _label(v, lines, 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for b in buttons:
		var btn := _button(v, b[0], b[1], 32)
		btn.custom_minimum_size = Vector2(520, 70)
	box.reset_size()
	box.position = (Vector2(1920, 1080) - box.get_combined_minimum_size()) * 0.5


func show_pause_menu() -> void:
	_dialog("Pauza", "Statistiky lze číst, boj stojí.", [
		["Pokračovat", func(): main.close_pause_menu()],
		["Restart bitvy", func(): main.ask_restart()],
		["Výběr obtížnosti", func(): main.ask_menu()],
		["Ladicí překryv (F3)", func(): main.toggle_debug()],
	])


func confirm(question: String, yes: Callable, no: Callable) -> void:
	_dialog(question, "Rozehraná bitva se ukončí.", [["Ano", yes], ["Ne", no]])


func show_result(b) -> void:
	var won: bool = b.phase == "won"
	_dialog_icon = "victory" if won else "defeat"
	_dialog("Vítězství!" if won else "Prohra",
		"Zbývající životy: %d · vlna %d / %d" % [b.lives, b.wave, b.total_waves], [
		["Hrát znovu", func(): main.restart(false)],
		["Výběr obtížnosti", func(): main.to_menu(false)],
	])
