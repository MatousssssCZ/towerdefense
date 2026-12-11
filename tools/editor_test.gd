extends SceneTree
## Kontroly Editoru mapy. Spuštění: godot --headless --path . -s tools/editor_test.gd
## Pozor: dočasně zapisuje user://map.json a na konci ho smaže (případnou tvou úpravu zálohuje a vrátí).

const Cfg = preload("res://scripts/config.gd")

var ed
var passed := 0
var failed := 0
var _started := false
var backup := ""


func check(c: bool, n: String) -> void:
	if c:
		passed += 1
		print("  OK   ", n)
	else:
		failed += 1
		print("  CHYBA ", n)


func _initialize() -> void:
	if FileAccess.file_exists(Cfg.MAP_USER):
		backup = FileAccess.get_file_as_string(Cfg.MAP_USER)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Cfg.MAP_USER))
	Cfg.reload_map()
	ed = load("res://scenes/editor.tscn").instantiate()
	ed.write_res = false
	root.add_child(ed)


func _process(_d: float) -> bool:
	if _started:
		return false
	_started = true
	print("Kontroly Editoru mapy")
	var res_before := FileAccess.get_file_as_string(Cfg.MAP_RES)
	var n_sites: int = ed.sites.size()
	var n_pts: int = ed.path.size()
	check(n_sites == 8 and n_pts == 6, "editor načte výchozí mapu (8 míst, 6 bodů trasy)")
	ed.move_item("site", 0, Vector2(400.4, 100.6))
	check(ed.sites[0]["pos"] == Vector2(400, 101), "místo jde přesunout (zaokrouhleno na px)")
	var i: int = ed.add_site(Vector2(640, 660))
	check(ed.sites.size() == 9 and i == 8, "místo jde přidat")
	ed.remove_site(8)
	check(ed.sites.size() == 8, "místo jde smazat")
	var k: int = ed.add_point(Vector2(600, 150))
	check(ed.path.size() == 7 and k == 1, "bod trasy se vloží do nejbližšího úseku")
	ed.remove_point(k)
	check(ed.path.size() == 6, "bod trasy jde smazat")
	var e: int = ed.add_point(ed.path[5] + Vector2(60, 0))
	check(e == 6 and ed.path.size() == 7, "klik za koncem trasu prodlouží")
	ed.remove_point(6)
	ed.add_site(ed.path[1])
	check(ed.problems().size() > 0, "editor upozorní na místo na cestě")
	ed.remove_site(ed.sites.size() - 1)
	ed.move_item("point", 2, ed.path[2] + Vector2(-20, 0))
	ed.sites[0]["name"] = "Testovací místo"
	check(ed.save(), "uložení proběhne")
	check(FileAccess.file_exists(Cfg.MAP_USER), "vznikne user://map.json")
	check(FileAccess.get_file_as_string(Cfg.MAP_RES) == res_before, "test nemění výchozí data/map.json")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	check(game.sites[0] == Vector2(400, 101) and game.site_names[0] == "Testovací místo", "hra načte uložená místa")
	check(game.path_pts[2] == ed.path[2], "hra načte upravenou trasu")
	game.queue_free()
	ed.restore_default()
	check(not FileAccess.file_exists(Cfg.MAP_USER) and ed.sites[0]["pos"] != Vector2(400, 101), "Výchozí mapa smaže úpravu a vrátí původní")
	if backup != "":
		var f := FileAccess.open(Cfg.MAP_USER, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("\nVýsledek: %d OK, %d chyb" % [passed, failed])
	quit(1 if failed > 0 else 0)
	return false
