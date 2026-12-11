extends Node2D
var board = preload("res://board.gd").new()
var rng := RandomNumberGenerator.new()
var playing := false
var transitioning := false
var best := 0
var save_path := "user://cocos-2048-best.cfg"
var pointer_start := Vector2.ZERO
var content: Node2D
var tiles: Array[ColorRect] = []
var numbers: Array[Label] = []
var score_label: Label
var best_label: Label
var music: AudioStreamPlayer
var curtain: ColorRect
const BACKGROUND := Color8(249,246,235)
const BROWN := Color8(172,157,142)
const PALETTE := [[197,183,169],[233,221,209],[232,217,187],[235,160,99],[237,128,78],[237,100,75],[236,69,43],[231,197,90],[231,193,72],[232,197,66],[232,194,46],[233,191,24],[53,51,44],[216,96,187]]
func _ready() -> void:
	ThemeDB.get_default_theme().default_font = preload("res://fonts/NotoSansCJKsc-Regular.otf")
	rng.randomize()
	var saved := ConfigFile.new()
	if saved.load(save_path)==OK: best = saved.get_value("game","best",0)
	music = AudioStreamPlayer.new()
	add_child(music)
	music.stream = load("res://assets/bgm.wav")
	if music.stream is AudioStreamWAV: music.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	if DisplayServer.get_name()!="headless": music.play()
	show_menu()
	curtain = ColorRect.new()
	curtain.color = Color.BLACK
	curtain.size = Vector2(640,1136)
	curtain.z_index = 100
	curtain.modulate.a = 0
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(curtain)
func clear_content() -> void:
	if is_instance_valid(content):
		remove_child(content)
		content.queue_free()
	content = Node2D.new()
	add_child(content)
	tiles.clear()
	numbers.clear()
func rect(pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.position = pos
	node.size = size
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(node)
	return node
func label(value: String, center: Vector2, font_size: int, color: Color, width: float=640) -> Label:
	var node := Label.new()
	node.text = value
	node.position = center-Vector2(width/2.0,font_size*.8)
	node.size = Vector2(width,font_size*1.6)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(node)
	return node
func show_menu() -> void:
	clear_content()
	playing = false
	var start := label("经典模式",Vector2(320,568),50,BROWN)
	start.name = "Start"
func sound(filename: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/"+filename+".wav")
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
func start_game() -> void:
	if transitioning: return
	sound("button")
	transition_to_board()
func transition_to_board() -> void:
	transitioning = true
	await create_tween().tween_property(curtain,"modulate:a",1.0,.75).finished
	build_board()
	await create_tween().tween_property(curtain,"modulate:a",0.0,.75).finished
	transitioning = false
func build_board() -> void:
	clear_content()
	board = preload("res://board.gd").new()
	playing = true
	rect(Vector2(32,1136-(1136.0/6-20)-570),Vector2(570,570),BROWN)
	rect(Vector2(240,44),Vector2(180,150),BROWN)
	rect(Vector2(430,44),Vector2(180,150),BROWN)
	rect(Vector2(20,44),Vector2(200,200),Color8(233,191,24))
	label("2048",Vector2(120,164),68,Color.WHITE,200)
	label("得分",Vector2(330,94),46,Color.WHITE,180)
	label("最高分",Vector2(520,94),46,Color.WHITE,180)
	score_label = label("0",Vector2(330,164),46,Color8(247,244,239),180)
	best_label = label(str(best),Vector2(520,164),46,Color8(247,244,239),180)
	label("合并数字以得到2048方块！",Vector2(320,340),40,BROWN,600)
	for row in 4:
		for col in 4:
			var x := 52+col*139
			var y := 1136-(1136.0/6+row*139)
			tiles.append(rect(Vector2(x,y-115),Vector2(115,115),Color8(197,183,169)))
			numbers.append(label("",Vector2(x+58.5,y-42.5),60,Color8(99,91,82),125))
	spawn_tile()
	spawn_tile()
	refresh()
func spawn_tile() -> void:
	if board.spawn(rng): sound("generate")
func refresh() -> void:
	for i in 16:
		var value: int = board.cells[i]
		var power := 0 if value==0 else int(log(float(value))/log(2.0))
		var rgb: Array = PALETTE[power] if power<PALETTE.size() else [244,0,22]
		tiles[i].color = Color8(rgb[0],rgb[1],rgb[2])
		numbers[i].text = "" if value==0 else str(value)
		numbers[i].add_theme_font_size_override("font_size",60 if value<128 else 50 if value<1024 else 38 if value<16384 else 30)
		numbers[i].add_theme_color_override("font_color",Color8(99,91,82) if value<=4 else Color8(247,244,239))
	best = maxi(best,board.score)
	score_label.text = str(board.score)
	best_label.text = str(best)
	for pair in [[score_label,board.score],[best_label,best]]:
		pair[0].add_theme_font_size_override("font_size",30 if pair[1]>100000 else 40 if pair[1]>9999 else 46)
func apply_move(direction: String) -> bool:
	if not playing or transitioning: return false
	var score_before: int = board.score
	if not board.move(direction): return false
	if board.score>score_before: sound("eliminate")
	spawn_tile()
	refresh()
	if board.is_game_over():
		_save_best()
		transition_to_board()
	return true
func _save_best() -> Error:
	var saved := ConfigFile.new()
	saved.set_value("game","best",best)
	return saved.save(save_path)
func swipe_direction(a: Vector2,b: Vector2) -> String:
	var delta := b-a
	if absf(delta.x)>absf(delta.y): return "left" if -delta.x+50>0 else "right"
	return "down" if delta.y+50>0 else "up"
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# Desktop convenience retained by the previous reference profile.
		if event.keycode==KEY_R and playing and not transitioning:
			build_board()
			return
		var direction: String = {KEY_LEFT:"left",KEY_RIGHT:"right",KEY_UP:"up",KEY_DOWN:"down"}.get(event.keycode,"")
		if not direction.is_empty(): apply_move(direction)
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			pointer_start = event.position
			if not playing and absf(event.position.x-320)<160 and absf(event.position.y-568)<50: start_game()
		elif playing: apply_move(swipe_direction(pointer_start,event.position))
func _process(_delta: float) -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify({"playing":playing,"transitioning":transitioning,"cells":board.cells,"score":board.score,"best":best}),true)
