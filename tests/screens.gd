extends SceneTree
## Snímky obrazovky pro kontrolu a pro grafika.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/screens.gd -- <složka> [720]

const Strategy = preload("res://scripts/measure/strategy.gd")

var main
var out := "user://screens"
var small := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	small = a.has("720")
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("snímek ", name, " ", img.get_size())


func sim(steps: int) -> void:
	for i in steps:
		if main.battle.phase != "wave":
			break
		main.battle.step()
		main._dispatch()
		main.view.advance(1.0 / 60.0)


func _run() -> void:
	await frames(5)
	if small:
		await shot("menu_720p")
		main.start_game()
		await _click_test()
		await _play_to_wave(6, 900)
		main.view.selected = 3
		await shot("bitva_720p")
		_report_missing()
		quit()
		return
	await shot("menu")
	main.start_game()
	await _click_test()
	main.start_game()
	await shot("priprava_s_ui")
	main.view.selected = 0
	await shot("nakupni_menu")
	main.view.selected = -1
	await _play_to_wave(6, 900)
	main.view.selected = 3
	await shot("bitva_1080p_s_ui")
	main.view.selected = -1
	main.hud.visible = false
	await shot("bitva_1080p_bez_ui")
	main.hud.visible = true
	# kasárna: náhled nového stanoviště
	main.view.selected = 2
	main.begin_rally()
	main.view.rally_preview = main.battle.rally_preview(2, Vector2(760, 470))
	await shot("kasarna_stanoviste")
	main.view.rally_mode = false
	main.view.selected = -1
	# čistý podklad pro grafika
	main.to_menu(true)
	main.menu.visible = false
	main.hud.visible = false
	for k in main.view.actors:
		main.view.actors[k].visible = false
	main.view.wheat_layer.visible = false
	await shot("podklad_cesta_parcely")
	main.view.debug = true
	await shot("podklad_osa_a_cisla")
	main.view.debug = false
	main.view.wheat_layer.visible = true
	main.hud.visible = true
	main.start_preview()
	await frames(10)
	await shot("vytvarny_nahled")
	main.start_stress()
	for i in 90:
		sim(1)
		await process_frame
	await shot("zatezovy_test")
	main.hud.visible = false
	await shot("zatezovy_test_bez_ui")
	main.hud.visible = true
	main.open_pause_menu()
	await shot("pauza")
	main.close_pause_menu()
	# celá bitva do konce (výhra nebo prohra podle strategie)
	main.start_game()
	await _play_to_wave(10, 0)
	while main.battle.phase == "wave":
		sim(600)
		await process_frame
	main._process(0.0)
	await frames(3)
	await shot("vysledek_" + main.battle.phase)
	_report_missing()
	quit()


func _report_missing() -> void:
	var ids := PackedStringArray(main.art.missing.keys())
	ids.sort()
	var txt := "Chybějící ID při kreslení: %d\n%s\nChyby načtení: %d\n%s\n" % [ids.size(), "\n".join(ids), main.art.load_errors.size(), "\n".join(main.art.load_errors)]
	var f := FileAccess.open(out.path_join("chybejici_id_%dp.txt" % root.size.y), FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	print(txt)


## T07: skutečná kliknutí myší v okně (souřadnice okna → herní souřadnice).
func _click_test() -> void:
	var win := root.get_visible_rect().size
	var scale := Vector2(root.size) / Vector2(1920, 1080)
	var ok := 0
	var lines := PackedStringArray()
	for i in main.battle.slots.size():
		var p: Vector2 = main.battle.slots[i].pos * scale
		await _click(p, MOUSE_BUTTON_LEFT)
		var hit: bool = main.view.selected == i
		ok += 1 if hit else 0
		lines.append("parcela %s: okno (%d,%d) → vybráno %s" % [main.battle.slots[i].id, p.x, p.y, "ano" if hit else "NE"])
		await _click(p, MOUSE_BUTTON_RIGHT)
	# klik na dolní panel nad cestou nesmí vybrat parcelu ani projít do mapy
	main.view.selected = -1
	await _click(Vector2(900, 1050) * scale, MOUSE_BUTTON_LEFT)
	var blocked: bool = main.view.selected == -1
	lines.append("klik do dolního panelu: mapa nereagovala = %s" % ("ano" if blocked else "NE"))
	# výběr věže a přepnutí priority kliknutím
	main.battle.build(3, "mage")
	await _click(main.battle.slots[3].pos * scale + Vector2(0, -20), MOUSE_BUTTON_LEFT)
	await frames(3)
	var btn: Button = main.hud.prio_btns["strongest"]
	var c := btn.get_global_rect().get_center()
	await _click(c * scale, MOUSE_BUTTON_LEFT)
	var prio_ok: bool = main.battle.slot_tower(3).priority == "strongest"
	lines.append("přepnutí priority kliknutím: %s" % ("ano" if prio_ok else "NE"))
	await shot("vyber_veze_%dp" % root.size.y)
	lines.append("okno %dx%d, výsledek %d/6" % [root.size.x, root.size.y, ok])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reports"))
	for path in [out.path_join("t07_klikani_%dx%d.txt" % [root.size.x, root.size.y]), "user://reports/t07_klikani_%dx%d.txt" % [root.size.x, root.size.y]]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("\n".join(lines))


func _click(p: Vector2, button: MouseButton) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m)
	await frames(2)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = p
		e.global_position = p
		e.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
		root.push_input(e)
		await frames(2)


func _play_to_wave(w: int, extra: int) -> void:
	var st = Strategy.new()
	st.setup(["MCBMAA", "321456321456321456", true])
	while main.battle.wave < w:
		st.prepare(main.battle)
		main.battle.start_wave()
		main._dispatch()
		if main.battle.wave == w:
			break
		while main.battle.phase == "wave":
			sim(600)
			await process_frame
	sim(extra)
	await frames(2)
