extends Node2D
signal landed
signal completed
const SETS = {
 &"Speed":[preload("res://burn/SpeedFire.png"),preload("res://burn/SpeedBody.png")],
 &"Standard":[preload("res://burn/StandardFire.png"),preload("res://burn/StandardBody.png")],
 &"Heavy":[preload("res://burn/HeavyFire.png"),preload("res://burn/HeavyBody.png")],
 &"Knife":[preload("res://burn/KnifeFire.png"),preload("res://burn/KnifeBody.png")],
 &"Blocker":[preload("res://burn/BlockerFire.png"),preload("res://burn/BlockerBody.png")],
 &"Acrobat":[preload("res://burn/AcrobatFire.png"),preload("res://burn/AcrobatBody.png")],
 &"Charger":[preload("res://burn/ChargerFire.png"),preload("res://burn/ChargerBody.png")],
 &"Bottle":[preload("res://burn/BottleFire.png"),preload("res://burn/BottleBody.png")]
}
# Host addition: Rosa's green fire (hue-shifted copies of the fire sheets).
const GREEN_FIRE = {
 &"Speed":preload("res://burn/SpeedFireGreen.png"),
 &"Standard":preload("res://burn/StandardFireGreen.png"),
 &"Heavy":preload("res://burn/HeavyFireGreen.png"),
 &"Knife":preload("res://burn/KnifeFireGreen.png"),
 &"Blocker":preload("res://burn/BlockerFireGreen.png"),
 &"Acrobat":preload("res://burn/AcrobatFireGreen.png"),
 &"Charger":preload("res://burn/ChargerFireGreen.png"),
 &"Bottle":preload("res://burn/BottleFireGreen.png")
}
# Host addition: face-up get-up after the landing (lie, sit, crouch, rise,
# stance), from the burn's own facing. Off for a KO, which keeps lying.
const GETUP = {
 &"Speed":preload("res://burn/SpeedGetUp.png"),
 &"Standard":preload("res://burn/StandardGetUp.png"),
 &"Heavy":preload("res://burn/HeavyGetUp.png"),
 &"Knife":preload("res://burn/KnifeGetUp.png"),
 &"Blocker":preload("res://burn/BlockerGetUp.png"),
 &"Acrobat":preload("res://burn/AcrobatGetUp.png"),
 &"Charger":preload("res://burn/ChargerGetUp.png"),
 &"Bottle":preload("res://burn/BottleGetUp.png")
}
const GETUP_TIMES = [0.12, 0.14, 0.14, 0.12, 0.12]   # 0.64 s in all
# Rivals kit: 7-frame get-ups, spread over each rival's recovery time.
const RIVAL_GETUP_SECONDS = {&"Knife":0.75,&"Blocker":1.20,&"Acrobat":0.60,&"Charger":0.95,&"Bottle":0.75}
static func getup_times(k) -> Array:
 if RIVAL_GETUP_SECONDS.has(k):
  var n=7
  var each=float(RIVAL_GETUP_SECONDS[k])/n
  var out=[]
  for i in n:
   out.append(each)
  return out
 return GETUP_TIMES
static func getup_total(k) -> float:
 var t=0.0
 for x in getup_times(k):
  t+=x
 return t
# Playback speed of the burn sheets (24 frames; the body lands on frame 20).
# Was 12 fps (2.0 s with 1.67 s in the air); 18 fps keeps it snappy.
const FPS:=18.0
const DURATION:=24.0/FPS
const AIR_TIME:=20.0/FPS
var getup:=true
var kind:=&"Standard"
# A House Staff enemy's own burn get-up (same layout as its role's), or null.
var getup_tex:Texture2D=null
var green:=false
var age:=0.0
var touching:=false
var glow:Node2D=null
func _ready():
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 # Effects pass: a soft additive copy of the flames makes them glow (fx/juice.gd).
 if preload("res://fx/juice.gd").glow:
  glow=Node2D.new()
  glow.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
  var m:=CanvasItemMaterial.new()
  m.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
  glow.material=m
  glow.draw.connect(_draw_glow)
  add_child(glow)
func _draw_glow():
 if getup_frame()>=0:
  return
 var k=mini(23,floori(age*FPS))
 var fire_tex=GREEN_FIRE[kind] if green else SETS[kind][0]
 var fade=clampf((DURATION-age)/0.4,0.0,1.0)
 glow.draw_texture_rect_region(fire_tex,Rect2(-106,-218,212,240),Rect2(k%6*192,floori(k/6)*224,192,224),Color(1,1,1,0.38*fade))
func _process(delta):
 age+=delta
 if age>=AIR_TIME and not touching:
  touching=true
  landed.emit()
 if age>=DURATION:
  set_process(false)
  completed.emit()
 queue_redraw()
 if glow!=null:
  glow.queue_redraw()
func getup_frame():
 if not getup or age<DURATION:
  return -1
 var t=age-DURATION
 var times=getup_times(kind)
 for i in times.size():
  t-=times[i]
  if t<0.0:
   return i
 return times.size()-1
func _draw():
 var g=getup_frame()
 if g>=0:
  draw_texture_rect_region(getup_tex if getup_tex!=null else GETUP[kind],Rect2(-96,-206,192,224),Rect2(g*192,0,192,224))
  return
 var k=mini(23,floori(age*FPS))
 var layers=[GREEN_FIRE[kind],SETS[kind][1]] if green else SETS[kind]
 for i in layers.size():
  # House Staff (Level 2): the last burn frame (F24) is the enemy's own body, its
  # own get-up F1, not the Level 1 role's body (Kane / Game Builder alias fix).
  if i==1 and k==23 and getup_tex!=null:
   draw_texture_rect_region(getup_tex,Rect2(-96,-206,192,224),Rect2(0,0,192,224))
   continue
  draw_texture_rect_region(layers[i],Rect2(-96,-206,192,224),Rect2(k%6*192,floori(k/6)*224,192,224))
