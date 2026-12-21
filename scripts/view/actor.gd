extends Node2D
## Jedna postava, budova nebo dekorace ve vrstvě řazené podle Y u paty.
## Pozice uzlu = pata. Kreslení deleguje na battle_view.

var view
var kind := ""
var key := ""
var ref
var ref2
var flip := false   # poslední orientace (ve svislém pohybu se drží)


func _draw() -> void:
	if view != null:
		view.draw_actor(self)
