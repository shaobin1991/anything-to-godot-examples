extends RefCounted
## rbmoman/pingpong b799063, source normalized coordinates; see SOURCE_LICENSE.txt.
var player := .5
var ai := .5
var x := .5
var y := .5
var vx := 0.0
var vy := 0.0
var rally := 0
var speed := 0.0
var rng := RandomNumberGenerator.new()
var random_provider: Callable = func(): return rng.randf()
func f(value: float) -> float:
	return PackedFloat32Array([value])[0]
func _init() -> void:
	rng.randomize()
func reset_ball() -> void:
	x = .5
	y = .5
	rally = 0
	speed = f(.45)
	var sector: float = [30,120,210,300][mini(int(random_provider.call()*4),3)]
	var angle := f(f(sector+f(random_provider.call()*30))*f(PI/180))
	vx = f(cos(angle))*f(.45)
	vy = f(sin(angle))*f(.45)
func collision(cx: float,cy: float) -> bool:
	var half_w := f(f(f(.015)*.5)+f(.012))
	var half_h := f(f(f(.18)*.5)+f(.012))
	return absf(x-cx)<=half_w and absf(y-cy)<=half_h
func bounce(cy: float,direction: float) -> void:
	rally += 1
	speed = minf(f(f(.45)*f(pow(f(1.08),rally))),f(.9))
	vx = absf(vx)*direction
	var offset := f((y-cy)/f(f(.18)*.5))
	vy = f(f(offset*speed)*f(.8))
	var length := sqrt(vx*vx+vy*vy)
	if length>0:
		vx = vx/length*speed
		vy = vy/length*speed
func tick(delta: float,axis: float) -> void:
	var dt := f(delta)
	player = clampf(f(player+f(f(f(axis)*f(.7))*dt)),f(f(.18)*.5),f(1-f(f(.18)*.5)))
	var direction := signf(y-ai)
	ai = clampf(f(ai+f(f(direction*f(.42))*dt)),f(f(.18)*.5),f(1-f(f(.18)*.5)))
	x += vx*dt
	y += vy*dt
	if y-f(.012)<=0:
		y = f(.012)
		vy = absf(vy)
	elif y+f(.012)>=1:
		y = f(1-f(.012))
		vy = -absf(vy)
	if vx<0 and collision(f(f(.04)+f(f(.015)*.5)),player): bounce(player,1)
	if vx>0 and collision(f(f(1-f(.04))-f(f(.015)*.5)),ai): bounce(ai,-1)
	if x<0 or x>1: reset_ball()
func snapshot() -> Dictionary:
	return {"player":player,"ai":ai,"ball":[x,y],"velocity":[vx,vy],"rally":rally,"speed":speed}
