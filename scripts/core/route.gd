extends RefCounted
## Osa trasy: přesná lomená čára road_center, kumulativní délky,
## převod postupu na souřadnice, projekce bodu a hranice průniku.

var points := PackedVector2Array()
var cum := PackedFloat32Array()   # kumulativní délka na začátku bodu i
var length := 0.0
var exit_progress := 0.0          # postup, kde poslední úsečka protne x = šířka plátna
var canvas := Vector2(1920, 1080)


func setup(layout: Dictionary) -> void:
	points.clear()
	cum.clear()
	for p in layout.road_center:
		points.append(Vector2(float(p[0]), float(p[1])))
	canvas = Vector2(float(layout.canvas[0]), float(layout.canvas[1]))
	var acc := 0.0
	cum.append(0.0)
	for i in range(1, points.size()):
		acc += points[i - 1].distance_to(points[i])
		cum.append(acc)
	length = acc
	# Průnik: poslední úsečka dosáhne x = canvas.x
	var a := points[points.size() - 2]
	var b := points[points.size() - 1]
	exit_progress = length
	if b.x != a.x and (canvas.x - a.x) * (b.x - a.x) >= 0.0:
		var t := clampf((canvas.x - a.x) / (b.x - a.x), 0.0, 1.0)
		exit_progress = cum[points.size() - 2] + a.distance_to(b) * t


func segment_at(progress: float) -> int:
	var n := points.size()
	if progress <= 0.0:
		return 0
	for i in range(1, n):
		if progress <= cum[i]:
			return i - 1
	return n - 2


func pos_at(progress: float) -> Vector2:
	var s := segment_at(progress)
	var a := points[s]
	var b := points[s + 1]
	var seg := cum[s + 1] - cum[s]
	if seg <= 0.0:
		return a
	var t := (progress - cum[s]) / seg
	if progress < 0.0:
		t = progress / seg
	return a.lerp(b, t)


func dir_at(progress: float) -> Vector2:
	var s := segment_at(progress)
	return (points[s + 1] - points[s]).normalized()


## Projekce bodu na osu. Při shodné vzdálenosti vyhrává dřívější úsek.
## Vrací {progress, point, distance}.
func project(p: Vector2) -> Dictionary:
	var best_d := INF
	var best_prog := 0.0
	var best_pt := points[0]
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < best_d - 1e-6:
			best_d = d
			best_pt = q
			best_prog = cum[i - 1] + a.distance_to(q)
	return {"progress": best_prog, "point": best_pt, "distance": best_d}


func on_canvas(p: Vector2) -> bool:
	return p.x >= 0.0 and p.y >= 0.0 and p.x <= canvas.x and p.y <= canvas.y
