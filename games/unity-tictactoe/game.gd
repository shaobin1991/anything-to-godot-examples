extends Node2D
## kadzyly/TicTacToe 542ad1a, MIT. Source models/controllers retained semantically.
const LINES := [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]
const DEFAULT := Color(.31401205,.47035193,.90943396)
const WIN := Color(.99607843,.8392157,.99607843)
const FAILED := Color(.19000004,.285,.551)
var cells: Array[int] = []
var turn_x := true
var status := "InGame"
var winning: Array = []
var pending := -1
var waiting := 0.0
var generation := 0
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func(): return rng.randf()
var buttons: Array[Button] = []
var icons: Array[TextureRect] = []
var winner: Label
var cross: Label
var circle: Label
func _ready() -> void:
	ThemeDB.get_default_theme().default_font = preload("res://assets/LiberationSans.ttf")
	rng.randomize()
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(.043137256,.023529412,.14901961)
	outline.border_color = DEFAULT
	outline.set_border_width_all(2)
	var panel := Panel.new()
	panel.position = Vector2(287,160)
	panel.size = Vector2(400,400)
	panel.add_theme_stylebox_override("panel",outline)
	add_child(panel)
	for i in 9:
		var cell = preload("res://Cell.tscn").instantiate()
		cell.position = Vector2(317+(i%3)*120,190+int(i/3)*120)
		add_child(cell)
		cell.pressed.connect(click_cell.bind(i))
		buttons.append(cell)
		icons.append(cell.get_node("Icon"))
	var turns := Panel.new()
	turns.position = Vector2(760,300)
	turns.size = Vector2(200,120)
	turns.add_theme_stylebox_override("panel",outline)
	add_child(turns)
	cross = text("X",Vector2(760,310),Vector2(100,100),60)
	circle = text("O",Vector2(860,310),Vector2(100,100),60)
	winner = text("",Vector2(760,205.56),Vector2(200,60),60)
	var reset := Button.new()
	reset.position = Vector2(760,450.67)
	reset.size = Vector2(200,60)
	reset.text = "Reset Game"
	reset.add_theme_font_size_override("font_size",24)
	reset.add_theme_stylebox_override("normal",outline)
	reset.add_theme_stylebox_override("hover",outline)
	reset.add_theme_stylebox_override("pressed",outline)
	reset.pressed.connect(reset_game)
	add_child(reset)
	reset_game()
func text(value: String,pos: Vector2,size_value: Vector2,font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.position = pos
	label.size = size_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	add_child(label)
	return label
func reset_game() -> void:
	generation += 1
	cells.assign([0,0,0,0,0,0,0,0,0])
	turn_x = true
	status = "InGame"
	winning = []
	pending = -1
	waiting = 0
	refresh()
func check(value: int) -> void:
	for line in LINES:
		if cells[line[0]]==value and cells[line[1]]==value and cells[line[2]]==value:
			winning = line.duplicate()
			status = "Win" if value==1 else "Loss"
			return
	if not cells.has(0): status = "Draw"
	else: turn_x = not turn_x
func click_cell(index: int) -> void:
	if not turn_x or status!="InGame" or cells[index]!=0: return
	cells[index] = 1
	check(1)
	if status=="InGame":
		var empty: Array[int] = []
		for i in 9:
			if cells[i]==0: empty.append(i)
		pending = empty[mini(int(random_provider.call()*empty.size()),empty.size()-1)]
		waiting = .3+random_provider.call()*.7
	refresh()
func advance_bot(delta: float) -> void:
	if pending<0 or status!="InGame": return
	waiting -= delta
	if waiting<=0:
		cells[pending] = 2
		check(2)
		pending = -1
		refresh()
func refresh() -> void:
	if icons.is_empty(): return
	for i in 9:
		icons[i].texture = load("res://assets/"+{0:"Empty",1:"diamond_icon",2:"circle_icon"}[cells[i]]+".png")
		icons[i].modulate = Color(.043137256,.023529412,.14901961) if cells[i]==0 else WIN if i in winning else FAILED if status=="Draw" else DEFAULT
		buttons[i].disabled = cells[i]!=0
		buttons[i].get_node("Border").visible = cells[i]==0
	cross.modulate = WIN if turn_x else DEFAULT
	circle.modulate = DEFAULT if turn_x else WIN
	winner.text = {"InGame":"","Win":"X win","Loss":"O win","Draw":"Draw"}[status]
func snapshot() -> Dictionary:
	return {"cells":cells,"turn_x":turn_x,"status":status,"pending":pending,"waiting":waiting,"winning":winning}
func _process(delta: float) -> void:
	advance_bot(delta)
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(snapshot()),true)
