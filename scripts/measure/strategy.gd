extends RefCounted
## Kontrolní strategie [rozmístění, nákupy, silný_mág] pro dávkové měření.
## V každé přípravě nakupuje od uloženého kurzoru, dokud stačí zlato. Nedostupnou položku nepřeskakuje.

const LETTERS := {"A": "archer", "M": "mage", "B": "barracks", "C": "catapult"}

var placement := ""
var plan := ""
var strong_mage := false
var cursor := 0


func setup(item: Array) -> void:
	placement = str(item[0])
	plan = str(item[1])
	strong_mage = bool(item[2])
	cursor = 0


func prepare(b) -> void:
	while cursor < plan.length():
		var slot := int(plan[cursor]) - 1
		var t = b.slot_tower(slot)
		var cost: int
		if t == null:
			cost = b.tower_cost(LETTERS[placement[slot]], 0)
		elif t.level >= 3:
			return  # nelze povýšit: nepřeskakovat
		else:
			cost = b.tower_cost(t.type, t.level)
		if b.gold < cost:
			return
		var r: Dictionary
		if t == null:
			var type: String = LETTERS[placement[slot]]
			r = b.build(slot, type)
			if r.ok and type == "mage" and strong_mage:
				b.set_priority(slot, "strongest")
		else:
			r = b.upgrade(slot)
		if not r.ok:
			return
		cursor += 1
