extends Node2D
## Ade0408/FlappyBird 91653b1, MIT, legacy Creator scene; SOURCE_LICENSE.txt.
var mode := -1
var bird_y := 6.0
var bird_angle := 0.0
var jump_time := -1.0
var jump_previous := 0.0
var jump_start_angle := 0.0
var jump_first := false
var player_accumulator := 0.0
var frame_clock := 0.0
var timer_clock := 0.0
var timer_first := false
var actors: Array[Dictionary] = []
var pairs: Array[Dictionary] = []
var score := 0
var best := 0
var second := 0
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func(): return rng.randf()
var panel_tween: Tween
var save_path := "user://creator-flappy.cfg"
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://source_config.json"))
func _ready() -> void:
	rng.randomize()
	var file := ConfigFile.new()
	if file.load(save_path)==OK:
		best = int(file.get_value("scores","best",0))
		second = int(file.get_value("scores","second",0))
	$player.area_entered.connect(collided)
	$scorePanel/playButton/Hit.pressed.connect(restart)
	initialize_data()
func initialize_data() -> void:
	pairs.clear()
	score = 0
	bird_y = 6
	$player.position = Vector2(-105,-bird_y)
	$scoreLabel/Text.text = "0"
	$scorePanel/glod.hide()
	$scorePanel/silver.hide()
	$scorePanel/new.hide()
func sound(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/"+name+".wav")
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
func start_round() -> void:
	mode = 1
	$tutorial.hide()
	timer_clock = 0
	timer_first = true
func flap() -> void:
	if mode==-1:
		start_round()
		return
	if mode!=1: return
	jump_time = -1
	if bird_y<200:
		jump_time = 0
		jump_previous = 0
		jump_start_angle = bird_angle
		jump_first = true
		sound("JUMP")
func player_step(delta: float) -> void:
	if bird_y>-130 and mode in [1,3]: bird_y -= 2.5
	if jump_time>=0:
		if jump_first: jump_first = false
		else: jump_time += delta
		var progress := clampf(jump_time/.2,0,1)
		bird_y += (progress-jump_previous)*80
		jump_previous = progress
		if jump_time<.15: bird_angle = lerpf(jump_start_angle,-30,jump_time/.15)
		elif jump_time<.2: bird_angle = -30
		else: bird_angle = lerpf(-30,30,clampf((jump_time-.2)/.25,0,1))
		if jump_time>=.45: jump_time = -1
	$player.position.y = -bird_y
	$player.rotation_degrees = bird_angle
func add_pair() -> void:
	if mode!=1: return
	var down = preload("res://PipeDown.tscn").instantiate()
	var up = preload("res://PipeUp.tscn").instantiate()
	$pipes.add_child(down)
	$pipes.add_child(up)
	var yy: float = 10+random_provider.call()*200
	up.position = Vector2(150,-yy)
	down.position = Vector2(150,-(yy-200))
	var pair := {"down":down,"up":up,"time":0.0,"first":true}
	actors.append(pair)
	pairs.append(pair)
func check_pipes() -> void:
	var index := 0
	while index<pairs.size():
		var pair: Dictionary = pairs[index]
		if pair.down.position.x<=-60 and mode==1:
			score += 1
			$scoreLabel/Text.text = str(score)
			sound("ADD")
		if pair.down.position.x<=-100: pairs.remove_at(index)
		index += 1
func collided(_area: Area2D) -> void:
	if mode!=1: return
	finish_round()
	sound("DIE")
func finish_round() -> void:
	mode = 3
	$scorePanel/currentScoreLabel/Text.text = str(score)
	if score>=best:
		if score>best:
			second = best
			$scorePanel/new.show()
		else: $scorePanel/new.hide()
		best = score
		$scorePanel/glod.show()
	elif score>=second and score<best:
		second = score
		$scorePanel/silver.show()
	else:
		$scorePanel/glod.hide()
		$scorePanel/silver.hide()
	$scorePanel/bestScoreLabel/Text.text = str(best)
	var file := ConfigFile.new()
	file.set_value("scores","best",best)
	file.set_value("scores","second",second)
	file.save(save_path)
	if panel_tween and panel_tween.is_valid(): panel_tween.kill()
	panel_tween = create_tween()
	panel_tween.tween_property($scorePanel,"position",Vector2(-1.8,-97),.35)
func restart() -> void:
	if mode!=3: return
	if panel_tween and panel_tween.is_valid(): panel_tween.kill()
	panel_tween = create_tween()
	panel_tween.tween_property($scorePanel,"position",Vector2(-1.8,-422),.35)
	initialize_data()
	mode = -1
	get_tree().create_timer(1).timeout.connect(start_round)
func _unhandled_input(event: InputEvent) -> void:
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT: flap()
	elif event is InputEventScreenTouch and event.pressed: flap()
func _process(delta: float) -> void:
	# Creator's default 60 Hz update makes its per-frame gravity meaningful.
	# Browser refresh rates must not multiply gravity while actions use seconds.
	player_accumulator += delta
	while player_accumulator+1e-9 >= 1.0/60.0:
		player_accumulator -= 1.0/60.0
		player_step(1.0/60.0)
	frame_clock = fmod(frame_clock+delta,.6)
	$player/Art.texture = load("res://assets/bird0_%d.png" % mini(int(frame_clock/.2),2))
	for pair in actors:
		if pair.first: pair.first = false
		else: pair.time += delta
		var xx := 150-minf(pair.time/2,1)*330
		pair.down.position.x = xx
		pair.up.position.x = xx
	for pair in [[$land,0],[$land2,288]]:
		pair[0].position.x -= 100*delta
		if pair[0].position.x<=pair[1]-288: pair[0].position.x = pair[1]
	if mode==1:
		if timer_first: timer_first = false
		else: timer_clock += delta
		if timer_clock>=1.5:
			timer_clock = fmod(timer_clock,1.5)
			add_pair()
			check_pipes()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)
func snapshot() -> Dictionary:
	return {"mode":mode,"bird_y":bird_y,"angle":bird_angle,"score":score,"best":best,"second":second,"pairs":pairs.size(),"panel":[float($scorePanel.position.x),float($scorePanel.position.y)]}
