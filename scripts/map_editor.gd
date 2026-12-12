extends Node2D
## Editor mapy: stavební místa a trasa nepřátel.
## Levé tlačítko: chytit a táhnout místo / bod trasy (v režimu Přidat: přidat).
## Pravé tlačítko: smazat místo / bod trasy.
## Uložení: user://map.json (má přednost před výchozí mapou). Při spuštění z Godot editoru
## se zapíše i res://data/map.json, takže se změna dostane do projektu.

const Cfg = preload("res://scripts/config.gd")

const VIEW_SCALE := 0.86
const VIEW_OFFSET := Vector2(90, 54)
const PICK := 16.0            # dosah kliknutí v px mapy

var data: Dictionary = {}
var path: Array = []          # Array[Vector2]
var sites: Array = []         # [{name, pos: Vector2}]
var path_width := 50.0
var site_radius := 26.0
var tool := "move"            # move | add_site | add_point
var drag_kind := ""           # "site" | "point"
var drag_index := -1
var selected_site := -1
var hover_kind := ""
var hover_index := -1
var mouse_map := Vector2.ZERO
var dirty := false
var show_ranges := true
var show_path := true
var write_res := true        # zapisovat i data/map.json při běhu z Godot editoru

var ui: CanvasLayer
var lbl_status: Label
var lbl_info: Label
var name_edit: LineEdit
var btn_tools: Dictionary = {}
var lbl_width: Label


func _ready() -> void:
	_load(Cfg.map())
	_build_ui()
	_refresh()


func _load(d: Dictionary) -> void:
	data = d.duplicate(true)
	path.clear()
	for p in data.get("path", []):
		path.append(Vector2(p[0], p[1]))
	sites.clear()
	for s in data.get("sites", []):
		sites.append({"name": String(s.get("name", "Místo")), "pos": Vector2(s["pos"][0], s["pos"][1])})
	path_width = float(data.get("path_width", 50))
	site_radius = float(data.get("site_radius", 26))
	selected_site = -1
	dirty = false


func to_dict() -> Dictionary:
	var d := data.duplicate(true)
	var pa: Array = []
	for p in path:
		pa.append([int(round(p.x)), int(round(p.y))])
	d["path"] = pa
	var sa: Array = []
	for s in sites:
		sa.append({"name": s["name"], "pos": [int(round(s["pos"].x)), int(round(s["pos"].y))]})
	d["sites"] = sa
	d["path_width"] = int(round(path_width))
	return d


# ---------------------------------------------------------------- úpravy (volá UI i testy)

func add_site(p: Vector2) -> int:
	sites.append({"name": "Místo %d" % (sites.size() + 1), "pos": p.round()})
	dirty = true
	return sites.size() - 1


func remove_site(i: int) -> void:
	if i >= 0 and i < sites.size():
		sites.remove_at(i)
		selected_site = -1
		dirty = true


## Vloží bod do nejbližšího úseku trasy (nebo prodlouží konec/začátek).
func add_point(p: Vector2) -> int:
	p = p.round()
	if path.size() < 2:
		path.append(p)
		dirty = true
		return path.size() - 1
	var best := 1
	var bd := INF
	var bc := Vector2.ZERO
	for i in range(1, path.size()):
		var c := Geometry2D.get_closest_point_to_segment(p, path[i - 1], path[i])
		var d := c.distance_to(p)
		if d < bd:
			bd = d
			best = i
			bc = c
	# Klik za koncem nebo před začátkem trasu prodlouží.
	if best == path.size() - 1 and bc.distance_to(path[path.size() - 1]) < 0.5:
		path.append(p)
		dirty = true
		return path.size() - 1
	if best == 1 and bc.distance_to(path[0]) < 0.5:
		path.insert(0, p)
		dirty = true
		return 0
	path.insert(best, p)
	dirty = true
	return best


func remove_point(i: int) -> void:
	if path.size() <= 2:
		_status("Trasa musí mít aspoň 2 body.")
		return
	path.remove_at(i)
	dirty = true


func move_item(kind: String, i: int, p: Vector2) -> void:
	p = Vector2(clampf(p.x, -80, 1360), clampf(p.y, -80, 800)).round()
	if kind == "site":
		sites[i]["pos"] = p
	else:
		path[i] = p
	dirty = true


func problems() -> Array:
	var out: Array = []
	if sites.is_empty():
		out.append("Mapa nemá žádné stavební místo.")
	if path.size() < 2:
		out.append("Trasa musí mít aspoň 2 body.")
	for i in sites.size():
		var p: Vector2 = sites[i]["pos"]
		if _dist_to_path(p) < path_width / 2 + 8:
			out.append("Místo %d zasahuje do cesty." % (i + 1))
		for j in range(i + 1, sites.size()):
			if p.distance_to(sites[j]["pos"]) < site_radius * 2.0:
				out.append("Místa %d a %d se překrývají." % [i + 1, j + 1])
		if p.x < 0 or p.x > 1280 or p.y < 44 or p.y > 720:
			out.append("Místo %d je mimo obrazovku." % (i + 1))
	return out


func save() -> bool:
	var pr := problems()
	if sites.is_empty() or path.size() < 2:
		_status("Nelze uložit: " + " ".join(pr))
		return false
	var txt := JSON.stringify(to_dict(), "  ", false)
	var f := FileAccess.open(Cfg.MAP_USER, FileAccess.WRITE)
	if f == null:
		_status("Nepodařilo se uložit do " + Cfg.MAP_USER)
		return false
	f.store_string(txt)
	f.close()
	var where := "uloženo (" + ProjectSettings.globalize_path(Cfg.MAP_USER) + ")"
	if write_res and OS.has_feature("editor"):
		var f2 := FileAccess.open(Cfg.MAP_RES, FileAccess.WRITE)
		if f2 != null:
			f2.store_string(txt)
			f2.close()
			where = "uloženo do projektu (data/map.json)"
	Cfg.reload_map()
	dirty = false
	_status("Mapa " + where + (". Pozor: " + " ".join(pr) if pr.size() > 0 else "."))
	return true


func restore_default() -> void:
	if Cfg.has_user_map():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Cfg.MAP_USER))
	Cfg.reload_map()
	_load(Cfg.default_map())
	_status("Obnovena výchozí mapa (data/map.json). Vlastní úprava smazána.")
	_refresh()


func _dist_to_path(p: Vector2) -> float:
	var bd := INF
	for i in range(1, path.size()):
		bd = minf(bd, Geometry2D.get_closest_point_to_segment(p, path[i - 1], path[i]).distance_to(p))
	return bd


# ---------------------------------------------------------------- vstup

func to_map(screen: Vector2) -> Vector2:
	return (screen - VIEW_OFFSET) / VIEW_SCALE


func _pick(p: Vector2) -> Array:
	for i in range(path.size() - 1, -1, -1):
		if p.distance_to(path[i]) <= PICK:
			return ["point", i]
	for i in range(sites.size() - 1, -1, -1):
		if p.distance_to(sites[i]["pos"]) <= site_radius + 6:
			return ["site", i]
	return ["", -1]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_map = to_map(event.position)
		if drag_kind != "":
			var p := mouse_map
			if Input.is_key_pressed(KEY_CTRL):
				p = p.snapped(Vector2(10, 10))
			move_item(drag_kind, drag_index, p)
		else:
			var h := _pick(mouse_map)
			hover_kind = h[0]
			hover_index = h[1]
		_refresh()
	elif event is InputEventMouseButton:
		var p := to_map(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if tool == "add_site":
				selected_site = add_site(p)
			elif tool == "add_point":
				add_point(p)
			else:
				var h := _pick(p)
				drag_kind = h[0]
				drag_index = h[1]
				selected_site = drag_index if drag_kind == "site" else -1
			_refresh()
		elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			drag_kind = ""
			drag_index = -1
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var h := _pick(p)
			if h[0] == "site":
				remove_site(h[1])
			elif h[0] == "point":
				remove_point(h[1])
			_refresh()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_set_tool("move")
			KEY_2:
				_set_tool("add_site")
			KEY_3:
				_set_tool("add_point")
			KEY_S:
				if event.ctrl_pressed:
					save()
					_refresh()


# ---------------------------------------------------------------- kreslení

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.12, 0.12, 0.13))
	draw_set_transform(VIEW_OFFSET, 0.0, Vector2(VIEW_SCALE, VIEW_SCALE))
	var bg: Texture2D = Cfg.tex(String(data.get("background", "")))
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, 1280, 720), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.32, 0.46, 0.24))
	draw_rect(Rect2(0, 0, 1280, 720), Color(1, 1, 1, 0.8), false, 2.0)
	draw_rect(Rect2(0, 0, 1280, 42), Color(0, 0, 0, 0.35))   # pruh horní lišty ve hře
	var font := ThemeDB.fallback_font
	if show_path and path.size() >= 2:
		var pts := PackedVector2Array(path)
		draw_polyline(pts, Color(1.0, 0.85, 0.3, 0.28), path_width, true)
		draw_polyline(pts, Color(1.0, 0.3, 0.2, 0.9), 2.5, true)
		for i in range(1, path.size()):
			var a: Vector2 = path[i - 1]
			var b: Vector2 = path[i]
			var m := (a + b) / 2
			var dir := (b - a).normalized()
			draw_colored_polygon(PackedVector2Array([m + dir * 9, m - dir * 5 + dir.orthogonal() * 6, m - dir * 5 - dir.orthogonal() * 6]), Color(1, 0.3, 0.2))
		for i in path.size():
			var p: Vector2 = path[i]
			var hl := hover_kind == "point" and hover_index == i
			draw_circle(p, 8 if hl else 5, Color(1, 1, 1) if hl else Color(1, 0.35, 0.25))
			draw_arc(p, 8 if hl else 5, 0, TAU, 20, Color(0, 0, 0), 1.5)
			var lab := "Start" if i == 0 else ("Brána" if i == path.size() - 1 else (str(i) if hl else ""))
			if lab != "":
				draw_string(font, p + Vector2(10, -8), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
	var tower_range := float(Cfg.balance()["buildings"]["strelecka"]["range"])
	for i in sites.size():
		var c: Vector2 = sites[i]["pos"]
		var t: Texture2D = null if bool(data.get("sites_in_background", false)) else Cfg.tex("res://assets/sprites/misto_%d.png" % (i % 4 + 1))
		var sel := i == selected_site
		var hl := hover_kind == "site" and hover_index == i
		if show_ranges and (sel or hl):
			draw_circle(c, tower_range, Color(1, 1, 1, 0.08))
			draw_arc(c, tower_range, 0, TAU, 64, Color(1, 1, 1, 0.6), 2.0)
		if t != null:
			var w := site_radius * 2.8
			var h := w * t.get_height() / t.get_width()
			draw_texture_rect(t, Rect2(c.x - w / 2, c.y - h / 2, w, h), false)
		var col := Color(1, 0.9, 0.2) if sel else (Color(1, 1, 1) if hl else Color(0, 0, 0, 0.5))
		var ring := PackedVector2Array()
		for k in 41:
			var a := TAU * k / 40.0
			ring.append(c + Vector2(cos(a) * (site_radius * 1.45 + 4), sin(a) * (site_radius * 0.6 + 4)))
		draw_polyline(ring, col, 2.5, true)
		draw_string(font, c + Vector2(-12, site_radius + 10), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color(1, 1, 1))
	if tool == "add_site":
		draw_arc(mouse_map, site_radius, 0, TAU, 32, Color(0.5, 1, 0.5, 0.8), 2.0)
	elif tool == "add_point":
		draw_circle(mouse_map, 6, Color(1, 0.6, 0.5, 0.7))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- UI

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var bar := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.1, 0.08, 0.95)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	bar.add_theme_stylebox_override("panel", st)
	bar.custom_minimum_size = Vector2(1280, 46)
	ui.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	var title := Label.new()
	title.text = "Editor mapy"
	title.add_theme_font_size_override("font_size", 18)
	hb.add_child(title)
	for t in [["move", "1 Posun"], ["add_site", "2 + Místo"], ["add_point", "3 + Bod trasy"]]:
		var b := _btn(t[1], func(): _set_tool(t[0]))
		b.toggle_mode = true
		btn_tools[t[0]] = b
		hb.add_child(b)
	hb.add_child(_btn("Cesta -", func():
		path_width = maxf(20, path_width - 2)
		dirty = true
		_refresh()))
	lbl_width = Label.new()
	hb.add_child(lbl_width)
	hb.add_child(_btn("Cesta +", func():
		path_width = minf(120, path_width + 2)
		dirty = true
		_refresh()))
	var cb_r := CheckBox.new()
	cb_r.text = "Dosah"
	cb_r.button_pressed = true
	cb_r.focus_mode = Control.FOCUS_NONE
	cb_r.toggled.connect(func(v): show_ranges = v; queue_redraw())
	hb.add_child(cb_r)
	var cb_p := CheckBox.new()
	cb_p.text = "Trasa"
	cb_p.button_pressed = true
	cb_p.focus_mode = Control.FOCUS_NONE
	cb_p.toggled.connect(func(v): show_path = v; queue_redraw())
	hb.add_child(cb_p)
	var cb_s := CheckBox.new()
	cb_s.text = "Cedule"
	cb_s.tooltip_text = "Zapnuto: na prázdných místech se kreslí cedule s kladivem.\nVypnuto: místa jsou namalovaná přímo v obrázku mapy."
	cb_s.button_pressed = not bool(data.get("sites_in_background", false))
	cb_s.focus_mode = Control.FOCUS_NONE
	cb_s.toggled.connect(func(v):
		data["sites_in_background"] = not v
		dirty = true
		_refresh())
	hb.add_child(cb_s)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	hb.add_child(_btn("Uložit", func():
		save()
		_refresh()))
	hb.add_child(_btn("Výchozí mapa", func(): restore_default()))
	hb.add_child(_btn("Hrát", func():
		if dirty and not save():
			return
		get_tree().change_scene_to_file("res://scenes/main.tscn")))
	hb.add_child(_btn("Zpět bez uložení", func(): get_tree().change_scene_to_file("res://scenes/main.tscn")))

	var bottom := HBoxContainer.new()
	bottom.position = Vector2(8, 676)
	bottom.size = Vector2(1264, 40)
	bottom.add_theme_constant_override("separation", 10)
	ui.add_child(bottom)
	var nl := Label.new()
	nl.text = "Název místa:"
	bottom.add_child(nl)
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size = Vector2(260, 0)
	name_edit.placeholder_text = "(vyber místo)"
	name_edit.text_changed.connect(func(t):
		if selected_site >= 0:
			sites[selected_site]["name"] = t
			dirty = true
			_refresh_status())
	bottom.add_child(name_edit)
	lbl_info = Label.new()
	lbl_info.add_theme_font_size_override("font_size", 13)
	lbl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(lbl_info)

	lbl_status = Label.new()
	lbl_status.position = Vector2(8, 650)
	lbl_status.size = Vector2(1264, 24)
	lbl_status.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	lbl_status.add_theme_font_size_override("font_size", 14)
	ui.add_child(lbl_status)
	_set_tool("move")


func _set_tool(t: String) -> void:
	tool = t
	for k in btn_tools:
		btn_tools[k].button_pressed = k == t
	_refresh()


func _status(t: String) -> void:
	if lbl_status != null:
		lbl_status.text = t


var _last_sel := -2


func _refresh() -> void:
	if lbl_width != null:
		lbl_width.text = "šířka %d" % int(path_width)
	if name_edit != null and _last_sel != selected_site:
		_last_sel = selected_site
		name_edit.text = sites[selected_site]["name"] if selected_site >= 0 and selected_site < sites.size() else ""
		name_edit.editable = selected_site >= 0
	_refresh_status()
	queue_redraw()


func _refresh_status() -> void:
	if lbl_info == null:
		return
	var help: String = {
		"move": "Táhni místo nebo bod trasy (Ctrl = mřížka 10 px). Pravé tlačítko = smazat.",
		"add_site": "Klikni a přidej stavební místo.",
		"add_point": "Klikni u trasy a vložíš bod; klik za koncem trasu prodlouží.",
	}[tool]
	var pr := problems()
	var t := "%s  |  Míst: %d, bodů trasy: %d  |  [%d, %d]%s" % [help, sites.size(), path.size(), int(mouse_map.x), int(mouse_map.y), "  |  neuloženo" if dirty else ""]
	if pr.size() > 0:
		t += "\nPozor: " + " ".join(pr)
	lbl_info.text = t
