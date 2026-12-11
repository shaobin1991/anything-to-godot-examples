extends Node2D
var model = preload("res://model.gd").new()
var food_clock := 0.0
func _ready() -> void:
	restart()
func restart() -> void:
	model.rng.seed = 20261205
	food_clock = 0
	model.initialize()
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_R: restart()
func _process(delta: float) -> void:
	# Desktop input explicitly substitutes for the source acceleration sensor.
	model.vx = (float(Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_LEFT)))*3
	model.vy = (float(Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_UP)))*3
	model.step()
	food_clock += delta
	if food_clock>=3:
		food_clock = fmod(food_clock,3)
		model.produce_food()
	queue_redraw()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(model.snapshot()),true)
func _draw() -> void:
	for i in range(model.segments.size()-1,-1,-1):
		var segment: Dictionary = model.segments[i]
		draw_set_transform(Vector2(segment.x,segment.y),segment.angle)
		draw_rect(Rect2(-15,-15,70,30),Color8(255,127,80))
		if i==0:
			draw_circle(Vector2(40,5),3,Color.BLACK)
			draw_circle(Vector2(40,-5),3,Color.BLACK)
	draw_set_transform(Vector2.ZERO,0)
	for food in model.drawn_foods: draw_rect(Rect2(food.x,food.y,40,40),Color8(0,191,255))
