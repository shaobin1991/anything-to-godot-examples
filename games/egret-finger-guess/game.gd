extends Node2D
## Source: chenyinkai/egret-games e541ba7, fingerGuess. SOURCE_LICENSE.txt.
var resources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://resources.json"))
var screen := "home"
var return_screen := "home"
var layer: Node2D
var score := 0
var saved_score := 0
var seconds := 45
var tick_time := 0.0
var left_type := 0
var right_type := 0
var accepting := false
var feedback := -1
var hand_left: Sprite2D
var hand_right: Sprite2D
var score_label: Label
var clock_label: Label
var answer_buttons: Array[TextureButton] = []
var feedback_sprite: Sprite2D
var round_tween: Tween
var timer_generation := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	ThemeDB.get_default_theme().default_font = load("res://fonts/NotoSansCJKsc-Regular.otf")
	rng.randomize()
	var save := ConfigFile.new()
	if save.load("user://finger-guess.cfg") == OK: saved_score = int(save.get_value("game","score",0))
	show_screen("home")

func texture(key: String) -> Texture2D:
	return load(resources[key])

func sprite(key: String, point: Vector2, scale_value := Vector2.ONE) -> Sprite2D:
	var node := Sprite2D.new()
	node.texture = texture(key)
	node.centered = false
	node.position = point
	node.scale = scale_value
	layer.add_child(node)
	return node

func label(text: String, point: Vector2, size: int, color := Color.WHITE) -> Label:
	var node := Label.new()
	node.text = text
	node.position = point
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",color)
	layer.add_child(node)
	return node

func button(key: String, center: Vector2, callback: Callable) -> TextureButton:
	var node := TextureButton.new()
	node.texture_normal = texture(key)
	node.position = center-node.texture_normal.get_size()*.5
	node.pivot_offset = node.texture_normal.get_size()*.5
	layer.add_child(node)
	node.button_down.connect(func(): node.scale = Vector2.ONE*1.05)
	node.button_up.connect(func(): node.scale = Vector2.ONE)
	node.mouse_exited.connect(func(): node.scale = Vector2.ONE)
	node.pressed.connect(callback)
	return node

func background() -> void:
	var node := TextureRect.new()
	node.texture = texture("bg_png")
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.size = Vector2(node.texture.get_width(),1136)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(node)

func show_screen(value: String) -> void:
	timer_generation += 1
	if round_tween != null and round_tween.is_valid(): round_tween.kill()
	if is_instance_valid(layer):
		remove_child(layer)
		layer.queue_free()
	layer = Node2D.new()
	add_child(layer)
	screen = value
	accepting = false
	answer_buttons.clear()
	if value == "home":
		sprite("logo_png",Vector2(20,100))
		button("btn_start_png",Vector2(320,800),func(): show_screen("game"))
		button("rank_png",Vector2(550,60),func(): open_rank("home"))
	elif value == "rank":
		background()
		var title := label("排行榜(前十)",Vector2(0,50),50,Color.GREEN)
		title.size.x = 640
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# The original has a placeholder URL and no rows without window.name.
		button("back_png",Vector2(320,1136*.76),func(): show_screen(return_screen))
	elif value == "over":
		sprite("5541c88bb1fd0_wx_jpg",Vector2.ZERO,Vector2(.5,.5))
		sprite("end1_png",Vector2(50,100))
		label(str(saved_score),Vector2(260,500),80,Color.RED)
		button("replay_png",Vector2(150,750),func(): show_screen("game"))
		button("rank_png",Vector2(300,750),func(): open_rank("over"))
		button("home_png",Vector2(450,750),func(): show_screen("home"))
	elif value == "game":
		start_game()

func open_rank(back: String) -> void:
	return_screen = back
	show_screen("rank")

func start_game() -> void:
	score = 0
	seconds = 45
	tick_time = 0
	feedback = -1
	background()
	sprite("top_png",Vector2.ZERO)
	score_label = label("0",Vector2(80,100),40)
	clock_label = label("45'00''",Vector2(250,110),40,Color.RED)
	hand_left = sprite("rock_png",Vector2(-50,468),Vector2(.6,.6))
	hand_right = sprite("rock_png",Vector2(690,468),Vector2(.6,.6))
	for hand in [hand_left,hand_right]: hand.offset.y = -texture("rock_png").get_height()*.5
	hand_right.rotation_degrees = 180
	var x := 0.0
	for i in 3:
		var key: String = ["left_png","middle_png","right_png"][i]
		var size := texture(key).get_size()
		var node := button(key,Vector2(x+size.x*.5,1136-size.y*.5),answer.bind(i))
		node.texture_pressed = texture(["left_press_png","middle_press_png","right_press_png"][i])
		answer_buttons.append(node)
		x += size.x
	shake()

func shake() -> void:
	accepting = false
	for node in answer_buttons: node.disabled = true
	for hand in [hand_left,hand_right]: hand.texture = texture("rock_png")
	var step := .13 if seconds >= 30 else .07 if seconds >= 15 else .04
	round_tween = create_tween()
	for angle in [20,-20,20,-20,20,-20,0]:
		round_tween.tween_property(hand_left,"rotation_degrees",float(angle),step)
		round_tween.parallel().tween_property(hand_right,"rotation_degrees",180.0-angle,step)
	round_tween.tween_callback(reveal)

func reveal() -> void:
	left_type = random_hand(rng.randf())
	right_type = random_hand(rng.randf())
	hand_left.texture = texture(["rock_png","paper_png","scissor_png"][left_type])
	hand_right.texture = texture(["rock_png","paper_png","scissor_png"][right_type])
	accepting = true
	for node in answer_buttons: node.disabled = false

func random_hand(value: float) -> int:
	return 0 if value < .33 else 1 if value < .66 else 2

func winner(left: int, right: int) -> int:
	if left == right: return 1
	return 0 if (left == 0 and right == 2) or (left == 1 and right == 0) or (left == 2 and right == 1) else 2

func answer(choice: int) -> void:
	if screen != "game" or not accepting: return
	accepting = false
	for node in answer_buttons: node.disabled = true
	feedback = int(choice == winner(left_type,right_type))
	if feedback == 1: score += 1
	score_label.text = str(score)
	feedback_sprite = sprite("true_png" if feedback == 1 else "fault_png",Vector2.ZERO)
	feedback_sprite.position.y = 568-feedback_sprite.texture.get_height()*.5-80
	var generation := timer_generation
	await get_tree().create_timer(.3).timeout
	if generation != timer_generation or screen != "game": return
	feedback_sprite.queue_free()
	feedback = -1
	shake()

func countdown_tick() -> void:
	if screen != "game": return
	seconds -= 1
	clock_label.text = str(seconds)+"'00''"
	if seconds == 0:
		saved_score = score
		var save := ConfigFile.new()
		save.set_value("game","score",saved_score)
		save.save("user://finger-guess.cfg")
		show_screen("over")

func _process(delta: float) -> void:
	if screen == "game":
		tick_time += delta
		if tick_time >= 1.0:
			tick_time = fmod(tick_time,1.0)
			countdown_tick()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)

func snapshot() -> Dictionary:
	return {"screen":screen,"score":score,"saved_score":saved_score,"seconds":seconds,"left":left_type,"right":right_type,"accepting":accepting,"feedback":feedback,"rank_service":"unconfigured"}
