extends Node2D
## Adapted from barrychen38/snake, commit 700c8ff. See SOURCE_LICENSE.txt.
const WIDTH := 640
const HEIGHT := 1136
const STEP := 12
var body: Array[Vector2i] = []
var direction := "UP"
var requested := "UP"
var food := Vector2i.ZERO
var dead := false
var threshold := 5
var frame_count := 0
var hold_time := -1.0
var popup_scale := 0.0
var popup_age := 0.0
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func() -> float: return rng.randf()
var source_clock := 0.0

func _ready() -> void:
	rng.randomize()
	reset_body()
	new_food()

func reset_body() -> void:
	body.clear()
	for i in 6: body.append(Vector2i(312,1056+i*12))
	direction = "UP"

func new_food() -> void:
	food = Vector2i(floori(random_provider.call()*(WIDTH-12)/12)*12,floori(random_provider.call()*(HEIGHT-12)/12)*12)

func restart() -> void:
	if not dead: return
	dead = false
	requested = "UP"
	threshold = 5
	reset_body()
	new_food()
	popup_scale = 0
	popup_age = 0
	queue_redraw()

func change_direction(value: String) -> void:
	requested = value

func move_snake() -> void:
	if dead: return
	var head := body[0]
	if head.x <= 0 or head.y <= 0 or head.x >= WIDTH or head.y >= HEIGHT or body.slice(1).has(head):
		dead = true
		popup_age = 0
		queue_redraw()
		return
	# Original checks food at the current head, before advancing this tick.
	if head == food:
		body.push_front(food)
		new_food()
	var next := requested
	if {"LEFT":"RIGHT","RIGHT":"LEFT","UP":"DOWN","DOWN":"UP"}[direction] == next:
		next = direction
	direction = next
	var delta: Vector2i = {"UP":Vector2i(0,-12),"DOWN":Vector2i(0,12),"LEFT":Vector2i(-12,0),"RIGHT":Vector2i(12,0)}[direction]
	body.push_front(body[0]+delta)
	body.pop_back()
	queue_redraw()

func source_frame() -> void:
	frame_count += 1
	if frame_count >= threshold:
		move_snake()
		frame_count = 0

func _process(delta: float) -> void:
	if hold_time >= 0:
		hold_time += delta
		if hold_time >= .3:
			threshold = 0
			hold_time = -1
	# Preserve the source's frame-counted speed at its declared 60Hz.
	source_clock += delta
	while source_clock >= 1.0/60:
		source_clock -= 1.0/60
		source_frame()
	if dead:
		popup_age = minf(.6,popup_age+delta)
		var t := popup_age/.6
		popup_scale = 1 if t >= 1 else 0 if t <= 0 else pow(2,-10*t)*sin((t-.075)*TAU/.3)+1
		queue_redraw()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed:
			match event.keycode:
				KEY_UP,KEY_W: change_direction("UP")
				KEY_RIGHT,KEY_D: change_direction("RIGHT")
				KEY_DOWN,KEY_S: change_direction("DOWN")
				KEY_LEFT,KEY_A: change_direction("LEFT")
				KEY_SPACE: restart()
			hold_time = 0
		else:
			threshold = 5
			hold_time = -1

func _draw() -> void:
	draw_rect(Rect2(food,Vector2(12,12)),Color.WHITE)
	for point in body: draw_rect(Rect2(point,Vector2(12,12)),Color.WHITE)
	if dead:
		draw_set_transform(Vector2(WIDTH*.5,HEIGHT*.5),0,Vector2.ONE*popup_scale)
		draw_rect(Rect2(-150,-100,300,200),Color(1,1,1,.6))
		draw_rect(Rect2(-150,-100,300,200),Color.WHITE,false,4)
		var font := ThemeDB.fallback_font
		var text := "You Die!!!"
		var size := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,30)
		draw_string(font,Vector2(-size.x*.5,10),text,HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color.WHITE)
		draw_set_transform(Vector2.ZERO)

func snapshot() -> Dictionary:
	var points: Array = []
	for point in body: points.append([point.x,point.y])
	return {"body":points,"direction":direction,"requested":requested,"food":[food.x,food.y],"dead":dead,"threshold":threshold,"frames":frame_count,"popup_scale":popup_scale}
