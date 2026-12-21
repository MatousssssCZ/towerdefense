extends SceneTree
## Krátký záznam bitvy v rychlosti 1× jako řada PNG (pro kontrolu animací grafikem).
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/video.gd -- <složka> [sekundy]
## Každý 4. simulační krok (60 Hz) = 15 snímků za sekundu obrazu.

const Strategy = preload("res://scripts/measure/strategy.gd")

var main
var out := "user://video"
var seconds := 8


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		seconds = int(a[1])
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	for i in 5:
		await process_frame
	main.start_game()
	var st = Strategy.new()
	st.setup(["MCBMAA", "321456321456321456", true])
	while main.battle.wave < 5:
		st.prepare(main.battle)
		main.battle.start_wave()
		main._dispatch()
		if main.battle.wave == 5:
			break
		while main.battle.phase == "wave":
			_sim(600)
			await process_frame
	_sim(420)   # nástup vlny 5
	var n := 0
	for f in seconds * 15:
		_sim(4)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		img.save_png(out.path_join("f%04d.png" % n))
		n += 1
	print("snímků ", n)
	quit()


func _sim(steps: int) -> void:
	for i in steps:
		if main.battle.phase != "wave":
			break
		main.battle.step()
		main._dispatch()
		main.view.advance(1.0 / 60.0)
