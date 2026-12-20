extends SceneTree
# Spuštění ve složce balíčku: godot --headless --script Kontrola.gd
var errors := 0
func check(ok: bool, message: String):
 if not ok:
  errors += 1
  printerr(message)
func _initialize():
 var root = get_script().resource_path.get_base_dir()
 var layout = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("Rozvrzeni.json")))
 var battle = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("Bitva.json")))
 var points := PackedVector2Array()
 for p in layout.road_center:
  points.append(Vector2(p[0],p[1]))
 check(points[0].x < 0 and points[-1].x > 1920, "Vstup nebo cíl")
 for i in range(1,points.size()):
  for j in range(i+2,points.size()):
   check(Geometry2D.segment_intersects_segment(points[i-1],points[i],points[j-1],points[j])==null,"Křížení cesty")
 check(layout.slots.size()==6 and battle.waves.size()==10,"Počty")
 var ids := []
 for slot in layout.slots:
  check(slot.initial=="empty" and slot.id not in ids, "Chyba parcely")
  ids.append(slot.id)
  var pos := Vector2(slot.x,slot.y)
  var distance := INF
  for i in range(1,points.size()):
   distance = min(distance,pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,points[i-1],points[i])))
  print(slot.id,"  osa cesty / px: ",snapped(distance,0.1))
  check(pos.y-168>=layout.hud_reserved_y[0][1] and pos.y+24<=layout.hud_reserved_y[1][0],"Překryv UI")
  check(distance>layout.road_width/2+42,"Pata zasahuje na cestu")
  for tower in battle.towers.values():
   check(distance<tower.range_px and tower.cost.size()==3 and tower.damage.size()==3,"Dosah nebo úrovně")
 var total := 0
 var gold := 0
 for wave in battle.waves:
  check(wave.size()>0,"Prázdná vlna")
  for group in wave:
   check(group.count>0 and group.gap>0 and group.start>=0,"Časování")
   total+=int(group.count)
   gold+=int(group.count*battle.enemies[group.enemy].gold)
 check(total==battle.checks.total and gold==battle.checks.rewards,"Součty")
 var cost = battle.towers.archer.cost
 var paid = cost[0]+cost[1]
 check(battle.gold-paid+floor(paid*battle.sell)==252,"Prodej")
 check(round(battle.towers.archer.damage[0]*(1-battle.enemies.armored.armor))==5,"Zbroj")
 print("Jednotky: ",total,"  Odměny: ",gold,"  Chyby: ",errors)
 quit(1 if errors else 0)
