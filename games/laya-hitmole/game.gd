extends Node2D
## victorruan/HitMole 6084c875, MIT; source engine 1.7.19.1beta.
var phase := "start"
var score := 0
var remaining := 1.0
var clock := 0.0
var view: Node2D
var game_view: Node2D
var hammer: Node2D
var hammer_anim: AnimationPlayer
var over_view: Node2D
var bar: Sprite2D
var moles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func(): return rng.randf()
func _ready() -> void:
	rng.randomize()
	show_menu()
func show_menu() -> void:
	phase = "start"
	if is_instance_valid(game_view): game_view.hide()
	if is_instance_valid(over_view): over_view.queue_free()
	view = preload("res://GameStart.tscn").instantiate()
	add_child(view)
	view.get_node("startBtn/Hit").pressed.connect(start_round)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func create_game() -> void:
	game_view = preload("res://Game.tscn").instantiate()
	add_child(game_view)
	for i in 9:
		var item := game_view.get_node("item%d" % i)
		var type := 1 if random_provider.call()<.3 else 2
		var normal := item.get_node("normal")
		var hit := item.get_node("hit")
		var score_image := item.get_node("scoreImg")
		normal.get_node("Art").texture = load("res://assets/mouse_normal_%d.png" % type)
		hit.get_node("Art").texture = load("res://assets/mouse_hit_%d.png" % type)
		score_image.get_node("Art").texture = load("res://assets/score_%d.png" % type)
		var button := TextureButton.new()
		button.texture_normal = normal.get_node("Art").texture
		button.focus_mode = Control.FOCUS_NONE
		normal.get_node("Art").hide()
		normal.add_child(button)
		button.pressed.connect(hit_mole.bind(i))
		moles.append({"type":type,"normal":normal,"hit":hit,"score":score_image,"shown":false,"hit_flag":false,"up_y":normal.position.y})
	bar = Sprite2D.new()
	bar.texture = preload("res://assets/progress_time$bar.png")
	bar.centered = false
	game_view.get_node("timeBar").add_child(bar)
	hammer = preload("res://Hammer.tscn").instantiate()
	game_view.add_child(hammer)
	hammer_anim = AnimationPlayer.new()
	hammer.add_child(hammer_anim)
	var library := AnimationLibrary.new()
	library.add_animation("hit",preload("res://hammer_hit.tres"))
	hammer_anim.add_animation_library("",library)
func start_round() -> void:
	view.queue_free()
	if not is_instance_valid(game_view): create_game()
	game_view.show()
	phase = "game"
	remaining = 1
	score = 0
	clock = 0
	update_digits(game_view.get_node("scoreNums"))
	bar.scale.x = 1
	hammer.show()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
func update_digits(root: Node2D) -> void:
	var value := score
	for i in range(9,-1,-1):
		var texture: AtlasTexture = root.get_node("item%d/Art" % i).texture
		texture.region.position.x = (value%10)*18
		value = int(value/10)
func add_score(amount: int) -> void:
	score = maxi(0,score+amount)
	if is_instance_valid(game_view): update_digits(game_view.get_node("scoreNums"))
func show_tick() -> void:
	remaining = maxf(0,remaining-1.0/20)
	bar.scale.x = remaining
	if remaining<=0:
		finish_round()
		return
	var index := mini(floori(random_provider.call()*9),8)
	if not moles[index].shown and not moles[index].hit_flag: show_mole(index)
func show_mole(index: int) -> void:
	var mole := moles[index]
	mole.normal.position.y = mole.up_y+25
	mole.normal.show()
	mole.shown = true
	var tween := create_tween()
	tween.tween_property(mole.normal,"position:y",float(mole.up_y),.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		if not mole.hit_flag:
			var delay := get_tree().create_timer(.4)
			delay.timeout.connect(hide_mole.bind(index)))
func hide_mole(index: int) -> void:
	var mole := moles[index]
	if mole.hit_flag: return
	var tween := create_tween()
	tween.tween_property(mole.normal,"position:y",float(mole.up_y+25),.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(reset_mole.bind(index))
func reset_mole(index: int) -> void:
	var mole := moles[index]
	mole.score.hide()
	mole.normal.hide()
	mole.hit.hide()
	mole.shown = false
	mole.hit_flag = false
func hit_mole(index: int) -> void:
	var mole := moles[index]
	mole.hit_flag = true
	mole.score.position.y += 30
	mole.score.scale = Vector2.ZERO
	mole.score.show()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(mole.score,"position:y",mole.score.position.y-30,.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(mole.score,"scale",Vector2.ONE,.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	mole.normal.hide()
	mole.hit.show()
	add_score(-100 if mole.type==1 else 100)
	get_tree().create_timer(1).timeout.connect(reset_mole.bind(index))
func finish_round() -> void:
	phase = "over"
	hammer.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	over_view = preload("res://GameOver.tscn").instantiate()
	over_view.position = Vector2(150,120)
	add_child(over_view)
	update_digits(over_view.get_node("scoreNums"))
	over_view.get_node("restartBtn/Hit").pressed.connect(show_menu)
func _input(event: InputEvent) -> void:
	if not is_instance_valid(hammer): return
	if event is InputEventMouseMotion or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventScreenTouch:
		hammer.position = event.position-Vector2(50,50)
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			hammer_anim.play("hit")
			hammer_anim.seek(0,true)
func _process(delta: float) -> void:
	if phase=="game":
		clock += delta
		if clock>=.5:
			clock = fmod(clock,.5)
			show_tick()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)
func snapshot() -> Dictionary:
	var states: Array = []
	for mole in moles: states.append({"type":mole.type,"shown":mole.shown,"hit":mole.hit_flag,"x":mole.normal.global_position.x,"y":mole.normal.global_position.y})
	return {"phase":phase,"score":score,"remaining":remaining,"moles":states}
