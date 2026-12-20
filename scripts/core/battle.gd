extends RefCounted
## Stav bitvy: jediný vlastník času, životů, zlata, ID, plánovaných příchodů a výsledku.
## Zpracuje příkazy (vrací {ok, reason}) a pevný krok 1/60 s. Vytváří události
## pro zobrazení a měření. Žádná závislost na scénách, kresbě ani vstupu.

const Route = preload("res://scripts/core/route.gd")

const STEP_HZ := 60
const FIRST_STRIKE_STEPS := 12        # 0,2 s
const LAUNCH_OFFSET := Vector2(0, -64) # výchozí bod střely nad patou věže
const PRIORITIES := ["first", "last", "strongest", "nearest"]
# Rozestavení tří vojáků kolem stanoviště: [posun podél cesty, posun do strany]
const GUARD_OFFSETS := [Vector2(0, 0), Vector2(-16, 22), Vector2(-16, -22)]

var B: Dictionary          # Bitva.json
var L: Dictionary          # Rozvrzeni.json
var route: Route
var profile                # Profile.gd (zmrazený zdroj HP)
var difficulty := "normal"
var requested_profile := "original"
var actual_profile := "original"
var profile_warning := ""
var sandbox := false       # výtvarný náhled / zátěžový test: vyřazeno z měření

var tick := 0              # globální simulační krok (běží jen ve vlně)
var wave_tick := 0         # krok od začátku aktuální vlny
var wave := 0              # počet zahájených vln (aktuální číslo vlny)
var total_waves := 10
var phase := "prep"        # prep | wave | won | lost
var paused := false
var lives := 0
var max_lives := 0
var gold := 0

var slots: Array = []      # [{id, num, pos, tower_id}]
var towers: Dictionary = {}  # id -> věž
var enemies: Array = []    # aktivní nepřátelé seřazení podle ID
var enemy_by_id: Dictionary = {}
var projectiles: Array = []
var schedule: Array = []   # [{tick, group, index, enemy}]
var spawn_cursor := 0

var next_enemy_id := 1
var next_tower_id := 1
var next_proj_id := 1
var cmd_order := 0
var cmd_tick := -1

var events: Array = []     # události pro zobrazení a měření (odebírá je odběratel)
var commands: Array = []   # záznam všech příkazů

var _interval_steps := {}
var _sell_milli := 700


func setup(battle_data: Dictionary, layout: Dictionary, prof, diff: String, requested: String, actual: String, warning := "") -> void:
	B = battle_data
	L = layout
	route = Route.new()
	route.setup(L)
	profile = prof
	difficulty = diff
	requested_profile = requested
	actual_profile = actual
	profile_warning = warning
	lives = int(B.lives)
	max_lives = lives
	gold = int(B.gold)
	total_waves = B.waves.size()
	_sell_milli = roundi(float(B.sell) * 1000.0)
	for t in B.towers:
		_interval_steps[t] = roundi(float(B.towers[t].interval) * STEP_HZ)
	var num := 1
	for s in L.slots:
		slots.append({"id": str(s.id), "num": num, "pos": Vector2(float(s.x), float(s.y)), "tower_id": -1})
		num += 1


# --------------------------------------------------------------------------
# Pomocné výpočty

static func physical_damage(dmg: int, armor: float) -> int:
	# max(1, round_half_up(dmg × (1 − zbroj))) v celočíselné aritmetice
	var keep := 1000 - roundi(armor * 1000.0)
	return maxi(1, (dmg * keep * 2 + 1000) / 2000)


func refund_for(invested: int) -> int:
	return invested * _sell_milli / 1000


func tower_cost(type: String, level_index: int) -> int:
	return int(B.towers[type].cost[level_index])


func tower_damage(t: Dictionary) -> int:
	return int(B.towers[t.type].damage[t.level - 1])


func tower_range(t: Dictionary) -> float:
	return float(B.towers[t.type].range_px)


func hp_multiplier(wave_number: int) -> float:
	return float(profile.matrix[difficulty][wave_number - 1])


func next_wave_number() -> int:
	return wave + 1 if phase == "prep" else wave


func slot_tower(slot_idx: int):
	if slot_idx < 0 or slot_idx >= slots.size():
		return null
	var tid: int = slots[slot_idx].tower_id
	return towers.get(tid) if tid >= 0 else null


func _emit(e: Dictionary) -> void:
	e["tick"] = tick
	e["wave"] = wave
	e["attr_wave"] = next_wave_number()   # nákupy v přípravě patří následující vlně
	events.append(e)


func drain_events() -> Array:
	var e := events
	events = []
	return e


# --------------------------------------------------------------------------
# Příkazy

func _log(cmd: String, slot_idx: int, arg: String, p, ok: bool, reason: String) -> Dictionary:
	if cmd_tick != tick:
		cmd_tick = tick
		cmd_order = 0
	var rec := {
		"tick": tick, "order": cmd_order, "wave": next_wave_number() if phase == "prep" else wave,
		"command": cmd, "slot": slots[slot_idx].id if slot_idx >= 0 and slot_idx < slots.size() else "",
		"argument": arg, "x": p.x if p is Vector2 else "", "y": p.y if p is Vector2 else "",
		"accepted": ok, "reason": reason,
	}
	cmd_order += 1
	commands.append(rec)
	_emit({"t": "command", "rec": rec})
	return {"ok": ok, "reason": reason}


func _common_check() -> String:
	if phase == "won" or phase == "lost":
		return "Bitva skončila"
	if paused:
		return "Pauza"
	return ""


func start_wave() -> Dictionary:
	var r := _common_check()
	if r == "" and phase != "prep":
		r = "Vlna už běží"
	if r == "" and wave >= total_waves:
		r = "Žádná další vlna"
	if r != "":
		return _log("start_wave", -1, "", null, false, r)
	wave += 1
	phase = "wave"
	wave_tick = 0
	_build_schedule()
	var res := _log("start_wave", -1, str(wave), null, true, "")
	_emit({"t": "wave_start", "lives": lives, "gold": gold, "mult": hp_multiplier(wave), "count": schedule.size()})
	return res


func _build_schedule() -> void:
	schedule.clear()
	spawn_cursor = 0
	var groups: Array = B.waves[wave - 1]
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		for i in int(g.count):
			var at := roundi((float(g.start) + i * float(g.gap)) * STEP_HZ)
			schedule.append({"tick": at, "group": gi, "index": i, "enemy": str(g.enemy)})
	schedule.sort_custom(func(a, b):
		if a.tick != b.tick: return a.tick < b.tick
		if a.group != b.group: return a.group < b.group
		return a.index < b.index)


func build(slot_idx: int, type: String) -> Dictionary:
	var r := _common_check()
	if r == "" and (slot_idx < 0 or slot_idx >= slots.size()):
		r = "Neplatná parcela"
	if r == "" and not B.towers.has(type):
		r = "Neznámý typ"
	if r == "" and slots[slot_idx].tower_id >= 0:
		r = "Parcela je obsazená"
	var cost := tower_cost(type, 0) if r == "" else 0
	if r == "" and gold < cost:
		r = "Chybí %d zl." % (cost - gold)
	if r != "":
		return _log("build", slot_idx, type, null, false, r)
	gold -= cost
	var s: Dictionary = slots[slot_idx]
	var t := {
		"id": next_tower_id, "slot": slot_idx, "type": type, "level": 1, "invested": cost,
		"priority": "first", "ready_at": 0, "soldiers": [], "rally": Vector2.ZERO, "rally_prog": 0.0,
		"blocked_steps": 0,
	}
	next_tower_id += 1
	towers[t.id] = t
	s.tower_id = t.id
	if type == "barracks":
		var pr := route.project(s.pos)
		t.rally_prog = pr.progress
		t.rally = pr.point
		var hp := int(B.towers.barracks.hp[0])
		for k in int(B.towers.barracks.guards):
			var g := {"num": k + 1, "hp": hp, "max_hp": hp, "state": "post", "pos": Vector2.ZERO,
				"target": Vector2.ZERO, "respawn_at": -1, "enemy": -1, "ready_at": 0, "strike_at": -1, "last_strike": -1000}
			t.soldiers.append(g)
		_place_guards(t, phase != "wave")
	var res := _log("build", slot_idx, type, null, true, "")
	_emit({"t": "build", "tower": t.id, "slot": slot_idx, "type": type, "cost": cost})
	return res


func upgrade(slot_idx: int) -> Dictionary:
	var r := _common_check()
	var t = slot_tower(slot_idx)
	if r == "" and t == null:
		r = "Parcela je prázdná"
	if r == "" and t.level >= 3:
		r = "Nejvyšší stupeň"
	var cost := tower_cost(t.type, t.level) if r == "" else 0
	if r == "" and gold < cost:
		r = "Chybí %d zl." % (cost - gold)
	if r != "":
		return _log("upgrade", slot_idx, "", null, false, r)
	gold -= cost
	t.invested += cost
	var old_max := int(B.towers[t.type].hp[t.level - 1]) if t.type == "barracks" else 0
	t.level += 1
	if t.type == "barracks":
		var new_max := int(B.towers.barracks.hp[t.level - 1])
		for g in t.soldiers:
			g.max_hp = new_max
			if g.state != "dead":
				g.hp = maxi(1, roundi(float(g.hp) * new_max / old_max))
	var res := _log("upgrade", slot_idx, str(t.level), null, true, "")
	_emit({"t": "upgrade", "tower": t.id, "slot": slot_idx, "level": t.level, "cost": cost})
	return res


func sell(slot_idx: int) -> Dictionary:
	var r := _common_check()
	var t = slot_tower(slot_idx)
	if r == "" and t == null:
		r = "Parcela je prázdná"
	if r != "":
		return _log("sell", slot_idx, "", null, false, r)
	var refund := refund_for(t.invested)
	gold += refund
	for g in t.soldiers:
		_unbind_guard(t, g)
	t.soldiers.clear()
	towers.erase(t.id)
	slots[slot_idx].tower_id = -1
	var res := _log("sell", slot_idx, str(refund), null, true, "")
	_emit({"t": "sell", "tower": t.id, "slot": slot_idx, "type": t.type, "refund": refund, "level": t.level, "blocked_steps": t.blocked_steps})
	return res


func set_priority(slot_idx: int, prio: String) -> Dictionary:
	var r := _common_check()
	var t = slot_tower(slot_idx)
	if r == "" and t == null:
		r = "Parcela je prázdná"
	if r == "" and t.type == "barracks":
		r = "Kasárna mají stanoviště"
	if r == "" and not PRIORITIES.has(prio):
		r = "Neznámá priorita"
	if r != "":
		return _log("priority", slot_idx, prio, null, false, r)
	t.priority = prio
	return _log("priority", slot_idx, prio, null, true, "")


## Ověří stanoviště bez změny stavu. Vrací {ok, reason, point, progress}.
func rally_preview(slot_idx: int, click: Vector2) -> Dictionary:
	var t = slot_tower(slot_idx)
	if t == null or t.type != "barracks":
		return {"ok": false, "reason": "Není kasárna", "point": click, "progress": 0.0}
	var pr := route.project(click)
	var res := {"ok": true, "reason": "", "point": pr.point, "progress": pr.progress}
	if not route.on_canvas(pr.point):
		res.ok = false
		res.reason = "Mimo mapu"
	elif pr.point.distance_to(slots[slot_idx].pos) > float(B.towers.barracks.range_px):
		res.ok = false
		res.reason = "Mimo dosah kasáren"
	return res


func set_rally(slot_idx: int, click: Vector2) -> Dictionary:
	var r := _common_check()
	var pv := {}
	if r == "":
		pv = rally_preview(slot_idx, click)
		if not pv.ok:
			r = pv.reason
	if r != "":
		return _log("rally", slot_idx, "", click, false, r)
	var t = slot_tower(slot_idx)
	t.rally = pv.point
	t.rally_prog = pv.progress
	for g in t.soldiers:
		_unbind_guard(t, g)
	_place_guards(t, phase != "wave")
	return _log("rally", slot_idx, "%.1f" % pv.progress, click, true, "")


func set_paused(p: bool) -> Dictionary:
	if phase == "won" or phase == "lost":
		return _log("pause", -1, str(p), null, false, "Bitva skončila")
	paused = p
	return _log("pause", -1, "on" if p else "off", null, true, "")


# --------------------------------------------------------------------------
# Vojáci

func guard_post(t: Dictionary, k: int) -> Vector2:
	var d := route.dir_at(t.rally_prog)
	var n := Vector2(-d.y, d.x)
	var o: Vector2 = GUARD_OFFSETS[k % GUARD_OFFSETS.size()]
	return t.rally + d * o.x + n * o.y


func _place_guards(t: Dictionary, direct: bool) -> void:
	var door: Vector2 = slots[t.slot].pos
	for g in t.soldiers:
		var k: int = g.num - 1
		g.target = guard_post(t, k)
		if g.state == "dead":
			continue
		if direct:
			g.pos = g.target
			g.state = "post"
		else:
			if g.pos == Vector2.ZERO:
				g.pos = door
			g.state = "walk"


func _unbind_guard(t: Dictionary, g: Dictionary) -> void:
	if g.enemy >= 0:
		var e = enemy_by_id.get(g.enemy)
		if e != null:
			e.bound = false
			e.guard_tower = -1
			e.guard_num = -1
		g.enemy = -1
		g.strike_at = -1


# --------------------------------------------------------------------------
# Pomůcky pro zkoušky a výtvarný náhled (nepoužívá je běžná hra)

func debug_spawn(type: String, progress: float, hp_override := -1) -> Dictionary:
	var e := _make_enemy(type)
	e.progress = progress
	e.pos = route.pos_at(progress)
	if hp_override > 0:
		e.hp = hp_override
		e.max_hp = hp_override
	return e


# --------------------------------------------------------------------------
# Simulační krok

func _make_enemy(type: String) -> Dictionary:
	var ed: Dictionary = B.enemies[type]
	var w := maxi(wave, 1)
	var hp: int = profile.spawn_hp(int(ed.hp), w)
	var e := {
		"id": next_enemy_id, "type": type, "hp": hp, "max_hp": hp, "progress": 0.0,
		"pos": route.pos_at(0.0), "speed": float(ed.speed) / STEP_HZ, "armor": float(ed.armor),
		"damage": int(ed.damage), "interval": roundi(float(ed.interval) * STEP_HZ),
		"gold": int(ed.gold), "leak": int(ed.leak), "leaking": false, "bound": false,
		"guard_tower": -1, "guard_num": -1, "ready_at": 0, "strike_at": -1, "last_hit": -1000, "last_strike": -1000,
	}
	next_enemy_id += 1
	enemies.append(e)
	enemy_by_id[e.id] = e
	_emit({"t": "spawn", "enemy": e.id, "type": type, "hp": hp})
	return e


func step() -> void:
	if phase != "wave" or paused:
		return
	# 1) příchody
	while spawn_cursor < schedule.size() and schedule[spawn_cursor].tick <= wave_tick:
		_make_enemy(schedule[spawn_cursor].enemy)
		spawn_cursor += 1
	# 2) vazby vojáků
	_bind_guards()
	# 3) naplánované zásahy
	var enemy_hits := {}   # enemy_id -> [[source_id, dmg]]
	var guard_hits := []   # [[tower, guard, dmg]]
	var keep: Array = []
	for p in projectiles:
		if p.kind == "stone":
			if p.impact_at <= tick:
				var r2: float = p.blast * p.blast
				for e in enemies:
					if e.hp > 0 and e.pos.distance_squared_to(p.point) <= r2 + 1e-6:
						_add_hit(enemy_hits, e.id, p.src, physical_damage(p.damage, e.armor))
				_emit({"t": "impact", "kind": "stone", "pos": p.point, "proj": p.id})
				continue
		elif p.arrived:
			var e = enemy_by_id.get(p.target)
			if e != null and e.hp > 0:
				var dmg: int = p.damage if p.kind == "magic" else physical_damage(p.damage, e.armor)
				_add_hit(enemy_hits, e.id, p.src, dmg)
				_emit({"t": "impact", "kind": p.kind, "pos": e.pos, "proj": p.id})
			continue
		keep.append(p)
	projectiles = keep
	for tid in _sorted_tower_ids():
		var t: Dictionary = towers[tid]
		if t.type != "barracks":
			continue
		for g in t.soldiers:
			if g.enemy < 0 or g.state == "dead":
				continue
			var e = enemy_by_id.get(g.enemy)
			if e == null:
				continue
			if g.strike_at >= 0 and g.strike_at <= tick:
				_add_hit(enemy_hits, e.id, t.id, physical_damage(tower_damage(t), e.armor))
				g.ready_at = tick + _interval_steps.barracks
				g.strike_at = g.ready_at
				g.last_strike = tick
				_emit({"t": "strike", "tower": t.id, "guard": g.num, "enemy": e.id})
			if e.strike_at >= 0 and e.strike_at <= tick:
				guard_hits.append([t, g, int(e.damage)])
				e.ready_at = tick + int(e.interval)
				e.strike_at = e.ready_at
				e.last_strike = tick
				_emit({"t": "enemy_strike", "enemy": e.id, "tower": t.id, "guard": g.num})
	# souběžné zásahy sečti, účinné poškození omez v pořadí ID zdrojů
	var dead_enemies: Array = []
	for eid in enemy_hits:
		var e: Dictionary = enemy_by_id[eid]
		var hits: Array = enemy_hits[eid]
		hits.sort_custom(func(a, b): return a[0] < b[0])
		var killer := -1
		for h in hits:
			var eff := mini(int(h[1]), int(e.hp))
			e.hp -= eff
			if eff > 0:
				_emit({"t": "damage", "enemy": eid, "src": h[0], "eff": eff})
			if e.hp <= 0 and killer < 0:
				killer = h[0]
		e.last_hit = tick
		if e.hp <= 0:
			dead_enemies.append([e, killer])
	var dead_guards: Array = []
	for gh in guard_hits:
		var g: Dictionary = gh[1]
		g.hp = maxi(0, g.hp - int(gh[2]))
		_emit({"t": "guard_hit", "tower": gh[0].id, "guard": g.num, "dmg": gh[2]})
		if g.hp <= 0:
			dead_guards.append(gh)
	# 4) úmrtí a odměny
	dead_enemies.sort_custom(func(a, b): return a[0].id < b[0].id)
	for de in dead_enemies:
		var e: Dictionary = de[0]
		gold += e.gold
		_release_enemy(e)
		_remove_enemy(e)
		_emit({"t": "kill", "enemy": e.id, "type": e.type, "src": de[1], "gold": e.gold, "pos": e.pos})
	for gh in dead_guards:
		var t: Dictionary = gh[0]
		var g: Dictionary = gh[1]
		_unbind_guard(t, g)
		g.state = "dead"
		g.respawn_at = tick + roundi(float(B.towers.barracks.respawn_s) * STEP_HZ)
		_emit({"t": "guard_death", "tower": t.id, "guard": g.num, "pos": g.pos})
	# 5) průniky a prohra
	for e in enemies.duplicate():
		if e.leaking and e.hp > 0:
			lives = maxi(0, lives - int(e.leak))
			_release_enemy(e)
			_remove_enemy(e)
			_emit({"t": "leak", "enemy": e.id, "type": e.type, "leak": e.leak})
	if lives <= 0:
		phase = "lost"
		projectiles.clear()
		tick += 1
		wave_tick += 1
		_emit({"t": "end", "result": "loss"})
		return
	# 6) konec vlny
	if spawn_cursor >= schedule.size() and enemies.is_empty():
		tick += 1
		wave_tick += 1
		_end_wave()
		return
	# 7) nové výstřely a pohyb
	_fire_towers()
	_respawn_guards()
	_move_projectiles()
	_move_enemies()
	_move_guards()
	_count_blocking()
	tick += 1
	wave_tick += 1


func _add_hit(hits: Dictionary, eid: int, src: int, dmg: int) -> void:
	if not hits.has(eid):
		hits[eid] = []
	hits[eid].append([src, dmg])


func _sorted_tower_ids() -> Array:
	var ids := towers.keys()
	ids.sort()
	return ids


func _release_enemy(e: Dictionary) -> void:
	if e.bound:
		var t = towers.get(e.guard_tower)
		if t != null:
			for g in t.soldiers:
				if g.enemy == e.id:
					g.enemy = -1
					g.strike_at = -1
		e.bound = false
		e.guard_tower = -1
		e.guard_num = -1


func _remove_enemy(e: Dictionary) -> void:
	enemies.erase(e)
	enemy_by_id.erase(e.id)


func _bind_guards() -> void:
	var block: float = float(B.towers.barracks.block_px)
	var b2 := block * block
	# pořadí: číslo parcely, číslo vojáka
	for s in slots:
		var t = towers.get(s.tower_id) if s.tower_id >= 0 else null
		if t == null or t.type != "barracks":
			continue
		for g in t.soldiers:
			if g.state != "post" or g.enemy >= 0:
				continue
			var best = null
			for e in enemies:
				if e.bound or e.leaking or e.hp <= 0:
					continue
				if g.pos.distance_squared_to(e.pos) > b2 + 1e-6:
					continue
				if best == null or e.progress > best.progress or (e.progress == best.progress and e.id < best.id):
					best = e
			if best != null:
				best.bound = true
				best.guard_tower = t.id
				best.guard_num = g.num
				g.enemy = best.id
				g.strike_at = maxi(tick + FIRST_STRIKE_STEPS, g.ready_at)
				best.strike_at = maxi(tick + FIRST_STRIKE_STEPS, best.ready_at)
				_emit({"t": "bind", "tower": t.id, "guard": g.num, "enemy": best.id})


func _end_wave() -> void:
	projectiles.clear()
	for tid in towers:
		var t: Dictionary = towers[tid]
		t.ready_at = 0
		for g in t.soldiers:
			g.enemy = -1
			g.strike_at = -1
			g.ready_at = 0
			g.respawn_at = -1
			g.hp = g.max_hp
			g.state = "post"
		_place_guards(t, true)
	var done := wave
	_emit({"t": "wave_end", "lives": lives, "gold": gold, "steps": wave_tick})
	if done >= total_waves:
		phase = "won"
		_emit({"t": "end", "result": "win"})
	else:
		phase = "prep"


func _pick_target(t: Dictionary):
	var origin: Vector2 = slots[t.slot].pos
	var r := tower_range(t)
	var r2 := r * r
	var best = null
	var best_d := 0.0
	for e in enemies:
		if e.hp <= 0 or e.leaking:
			continue
		var d: float = origin.distance_squared_to(e.pos)
		if d > r2 + 1e-6:
			continue
		if best == null:
			best = e
			best_d = d
			continue
		var better := false
		match t.priority:
			"first":
				better = e.progress > best.progress
			"last":
				better = e.progress < best.progress
			"strongest":
				better = e.hp > best.hp
			"nearest":
				better = d < best_d
		# shoda: nižší ID (seznam je seřazený podle ID, takže stávající vítěz zůstává)
		if better:
			best = e
			best_d = d
	return best


func _fire_towers() -> void:
	for s in slots:
		if s.tower_id < 0:
			continue
		var t: Dictionary = towers[s.tower_id]
		if t.type == "barracks" or t.ready_at > tick:
			continue
		var e = _pick_target(t)
		if e == null:
			continue
		t.ready_at = tick + _interval_steps[t.type]
		var td: Dictionary = B.towers[t.type]
		var p := {"id": next_proj_id, "src": t.id, "slot": t.slot, "damage": tower_damage(t),
			"target": e.id, "arrived": false, "pos": s.pos + LAUNCH_OFFSET, "from": s.pos + LAUNCH_OFFSET,
			"fired": tick}
		next_proj_id += 1
		match t.type:
			"archer":
				p.kind = "arrow"
				p.speed = float(td.projectile_px_s) / STEP_HZ
			"mage":
				p.kind = "magic"
				p.speed = float(td.projectile_px_s) / STEP_HZ
			"catapult":
				p.kind = "stone"
				p.point = e.pos
				p.blast = float(td.blast_px)
				p.impact_at = tick + roundi(float(td.flight_s) * STEP_HZ)
		projectiles.append(p)
		_emit({"t": "shot", "tower": t.id, "slot": t.slot, "kind": p.kind, "enemy": e.id, "proj": p.id})


func _respawn_guards() -> void:
	for tid in _sorted_tower_ids():
		var t: Dictionary = towers[tid]
		for g in t.soldiers:
			if g.state == "dead" and g.respawn_at >= 0 and g.respawn_at <= tick:
				g.state = "walk"
				g.hp = g.max_hp
				g.respawn_at = -1
				g.pos = slots[t.slot].pos
				g.target = guard_post(t, g.num - 1)
				_emit({"t": "guard_respawn", "tower": t.id, "guard": g.num})


func _move_projectiles() -> void:
	var keep: Array = []
	for p in projectiles:
		if p.kind == "stone":
			var k := clampf(float(tick + 1 - p.fired) / float(p.impact_at - p.fired), 0.0, 1.0)
			p.pos = p.from.lerp(p.point, k)
			keep.append(p)
			continue
		var e = enemy_by_id.get(p.target)
		if e == null or e.hp <= 0:
			continue  # cíl zemřel nebo prošel: střela končí bez nového cíle
		var to: Vector2 = e.pos - p.pos
		var dist := to.length()
		if dist <= p.speed:
			p.pos = e.pos
			p.arrived = true
		else:
			p.pos += to / dist * p.speed
		keep.append(p)
	projectiles = keep


func _move_enemies() -> void:
	for e in enemies:
		if e.bound or e.leaking:
			continue
		e.progress += e.speed
		if e.progress >= route.exit_progress:
			e.progress = route.exit_progress
			e.leaking = true
		e.pos = route.pos_at(e.progress)


func _move_guards() -> void:
	var sp: float = float(B.towers.barracks.walk_px_s) / STEP_HZ
	for tid in _sorted_tower_ids():
		var t: Dictionary = towers[tid]
		for g in t.soldiers:
			if g.state != "walk":
				continue
			var to: Vector2 = g.target - g.pos
			if to.length() <= sp:
				g.pos = g.target
				g.state = "post"
			else:
				g.pos += to.normalized() * sp


func _count_blocking() -> void:
	for tid in towers:
		var t: Dictionary = towers[tid]
		for g in t.soldiers:
			if g.enemy >= 0:
				t.blocked_steps += 1


# --------------------------------------------------------------------------
# Přehled

func alive_count() -> int:
	return enemies.size()


func scheduled_remaining() -> int:
	return schedule.size() - spawn_cursor
