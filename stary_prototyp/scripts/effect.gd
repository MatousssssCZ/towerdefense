extends Node2D
## Krátký vizuální efekt: kruh zásahu, výbuch, plovoucí text.

var game
var kind := "ring"
var t := 0.0
var life := 0.3
var radius := 10.0
var color := Color.WHITE
var text := ""


func _ready() -> void:
	z_index = 2


func update(dt: float) -> void:
	t += dt
	queue_redraw()
	if t >= life:
		game.remove_effect(self)


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	match kind:
		"ring":
			draw_arc(Vector2.ZERO, radius * (0.5 + 0.5 * k), 0, TAU, 24, Color(color, 1.0 - k), 2.5)
		"blast":
			draw_circle(Vector2.ZERO, radius * (0.5 + 0.5 * k), Color(color, 0.55 * (1.0 - k)))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(color, 0.8 * (1.0 - k)), 2.0)
		"text":
			draw_string(ThemeDB.fallback_font, Vector2(-30, -10 - k * 18), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 14, Color(color, 1.0 - k))
