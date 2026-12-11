extends Node2D
var model = preload("res://model.gd").new()
func _ready() -> void:
	model.reset_ball()
func _process(delta: float) -> void:
	# Source W/Up axis is positive; normalized screen Y grows downward.
	var axis := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))-float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	model.tick(delta,axis)
	queue_redraw()
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__port_state="+JSON.stringify(model.snapshot()),true)
func glow(center: Vector2,half: Vector2,color: Color) -> void:
	for pair in [[8,.1],[4,.2],[0,1.0]]:
		var size := half+Vector2.ONE*float(pair[0])
		draw_rect(Rect2(center-size,size*2),Color(color,float(pair[1])))
func _draw() -> void:
	for yy in range(0,720,30): draw_line(Vector2(640,yy),Vector2(640,mini(yy+18,720)),Color(.7,.7,.7),2)
	glow(Vector2((.04+.015*.5)*1280,model.player*720),Vector2(.015*.5*1280,.18*.5*720),Color.WHITE)
	glow(Vector2((1-.04-.015*.5)*1280,model.ai*720),Vector2(.015*.5*1280,.18*.5*720),Color.WHITE)
	var center := Vector2(model.x*1280,model.y*720)
	var radius := .012*1280
	for pair in [[8,.1],[4,.2]]:
		var rr := radius+float(pair[0])
		draw_rect(Rect2(center-Vector2.ONE*rr,Vector2.ONE*rr*2),Color(1,1,0,float(pair[1])))
	var yy := -radius
	while yy<=radius:
		var dx := sqrt(maxf(0,radius*radius-yy*yy))
		draw_line(center+Vector2(-dx,yy),center+Vector2(dx,yy),Color.YELLOW,1)
		yy += 1
	for row in range(0,720,3): draw_line(Vector2(0,row),Vector2(1280,row),Color(0,0,0,.3),1)
	for area in [Rect2(0,0,80,720),Rect2(1200,0,80,720),Rect2(0,0,1280,80),Rect2(0,640,1280,80)]: draw_rect(area,Color(0,0,0,.55))
