extends SceneTree
## Vyfotí skutečné okno hry v několika situacích (potřebuje grafiku, ne --headless).
## Spuštění: godot --path . -s tools/screenshot.gd -- <výstupní složka>

var game
var frame := 0
var out := "user://"
var shots := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("uloženo ", name)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			_shot("1_obtiznost")
			game.start_game("normalni")
		10:
			_shot("2_napoveda")
			game.hud.hide_help()
			game.gold = 2000
			game.build(4, "strelecka")
			game.build(5, "kasarna")
			game.build(3, "magicka")
			game.build(7, "dilna")
			game.select_site(1)
		14:
			var b: Button = game.hud.menu_buttons[0][0]
			b.mouse_entered.emit()
		18:
			_shot("3_menu_stavby")
			game.select_site(-1)
			game.wave_index = 3
			game.start_wave()
			for i in 1500:
				game.tick(1.0 / 60.0)
		22:
			game.select_site(5)
		26:
			_shot("4_boj")
			game.select_site(-1)
			game.enter_mode("fire")
			game.mouse_pos = game.pos_at(1500)
		30:
			game.overlay.queue_redraw()
		34:
			game.lives = 1
			for e in game.enemies.duplicate():
				e.progress = game.path_len - 1
			game.tick(0.1)
		40:
			_shot("5_souhrn")
			game.queue_free()
			var ed = load("res://scenes/editor.tscn").instantiate()
			ed.write_res = false
			root.add_child(ed)
			ed.selected_site = 4
		46:
			_shot("6_editor")
			return true
	return false
