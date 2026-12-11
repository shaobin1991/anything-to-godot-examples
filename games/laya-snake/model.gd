extends RefCounted
## Official InputDevice_GluttonousSnake.ts, cee6683, MIT. Coordinates stay binary64.
var segments: Array[Dictionary] = []
var foods: Array[Dictionary] = []
var drawn_foods: Array[Dictionary] = []
var target_x := 320.0
var target_y := 240.0
var vx := 0.0
var vy := 0.0
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func(): return rng.randf()
func initialize() -> void:
	segments.clear()
	foods.clear()
	drawn_foods.clear()
	target_x = 320
	target_y = 240
	vx = 0
	vy = 0
	for i in 5:
		add_segment()
		if i==0:
			segments[0].angle = PI
			segments[0].x = 360.0
			segments[0].y = 240.0
	produce_food()
func add_segment() -> void:
	var segment := {"x":0.0,"y":0.0,"angle":0.0}
	if not segments.is_empty():
		var previous: Dictionary = segments.back()
		segment.angle = previous.angle
		segment.x = previous.x-cos(segment.angle)*40
		segment.y = previous.y-sin(segment.angle)*40
	segments.append(segment)
func produce_food() -> void:
	if foods.size()==5: return
	var food := {"x":random_provider.call()*640,"y":random_provider.call()*480}
	foods.append(food)
	drawn_foods.append(food)
func step() -> void:
	target_x = clampf(target_x+vx,0,640)
	target_y = clampf(target_y+vy,0,480)
	for i in range(foods.size()-1,-1,-1):
		var food := foods[i]
		if target_x>=food.x and target_x<food.x+40 and target_y>=food.y and target_y<food.y+40:
			add_segment()
			# Source removes from stage although parent is Main.box2D; visible food remains.
			foods.remove_at(i)
	var tx := target_x
	var ty := target_y
	for segment in segments:
		var angle := atan2(ty-segment.y,tx-segment.x)
		segment.angle = angle
		var px: float = segment.x+cos(angle)*40
		var py: float = segment.y+sin(angle)*40
		segment.x = tx-(px-segment.x)
		segment.y = ty-(py-segment.y)
		tx = segment.x
		ty = segment.y
func snapshot() -> Dictionary:
	return {"target":[target_x,target_y],"velocity":[vx,vy],"segments":segments,"foods":foods,"drawn_foods":drawn_foods}
