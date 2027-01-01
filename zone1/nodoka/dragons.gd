extends Node2D
signal struck(enemy:Node2D, lane:StringName)
signal finished
const ART = preload("res://nodoka/Dragons.png")
const RING = preload("res://nodoka/Circle.png")
const FX = [preload("res://nodoka/NodokaFire.png"),preload("res://nodoka/SayokoFire.png")]
# Twin Dragon Fire V2 native FX (Kane, test only), 1:1.
const RIBBON = [preload("res://nodoka/td_violet_ribbon.png"),preload("res://nodoka/td_gold_ribbon.png")]   # 4x4 of 844x104
const HEAD = [preload("res://nodoka/td_violet_head.png"),preload("res://nodoka/td_gold_head.png")]         # 4x2 of 320x104, nose 316,52
const WINDUP = preload("res://nodoka/td_windup_glow.png")   # 6 x 64x64, row 0 violet / row 1 gold
@export var lanes := Vector2(400,512)
@export var tolerance := 18.0
@export var enemy_group := &"enemies"
var time := -1.0
var only_lane := -1   # host: -1 draws both dragons; 0 Nodoka (top), 1 Sayoko (bottom)
var hits_enabled := true
var already := {}
var can_hit := Callable()   # host: extra test for an enemy the fire touches
# The sisters stay put while the view scrolls, so the fire runs past the screen
# edge: 844 px of the sheet, then its steady part mirrored back and forth.
const SCREEN := 844.0
const REPEAT := 600.0
const REACH := SCREEN + REPEAT * 2.0
func _ready():
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
func cast():
 already.clear()
 time=0.0
 queue_redraw()
func extent():
 return clampf((time-1.25)/0.48,0,1)*clampf((3.46-time)/0.23,0,1)
# Fire length from x 116: crosses the screen in 0.48 s, then keeps going to REACH.
func fire_length() -> float:
 return clampf((time-1.25)/0.48*SCREEN,0,REACH)*clampf((3.46-time)/0.23,0,1)
func _process(dt):
 if time<0: return
 time+=dt
 if time>=4.15:
  time=-1
  finished.emit()
 elif extent()>0 and hits_enabled:
  for enemy in get_tree().get_nodes_in_group(enemy_group):
   if not enemy is Node2D or already.has(enemy.get_instance_id()) or not enemy.is_visible_in_tree(): continue
   var pos=to_local(enemy.global_position)
   for p in 2:
    if abs(pos.y-lanes[p])<=tolerance and pos.x>=0 and pos.x<=116+fire_length() and (not can_hit.is_valid() or can_hit.call(enemy)):
     already[enemy.get_instance_id()]=true
     struck.emit(enemy,&"top" if p==0 else &"bottom")
     break
 queue_redraw()
func _draw():
 if time<0: return
 var f=floori(time*24)
 var j=0 if time<0.8 or time>=3.46 else (1 if time<1.25 else 2+(((f-30)>>2)&1))
 var h=clampf(time/0.32,0,1)*clampf((4.13-time)/0.4,0,1)
 var v=clampf((time-0.22)/0.49,0,1)*clampf((4-time)/0.42,0,1)
 for p in 2:
  if only_lane>=0 and p!=only_lane: continue
  var y=lanes[p]
  var ring_col=Color("e0aaff" if p==0 else "ffd45b")
  ring_col.a=h
  if h>0: draw_texture_rect(RING,Rect2(80-72*h,y-24*h,144*h,48*h),false,ring_col)
  var a=roundi(132*v)
  if a>0: draw_texture_rect_region(ART,Rect2(-16,y-a,192,a),Rect2(j*192,p*160+145-a,192,a))
  if j==1:
   # Faint windup glow at the real mouth (Kane), 0.80-1.25.
   var wc=Vector2(122,y-(77 if p==0 else 74))
   draw_texture_rect_region(WINDUP,Rect2(wc-Vector2(32,32),Vector2(64,64)),Rect2(mini(5,int((time-0.8)*12))*64,p*64,64,64))
  for m in 17:
   var b=fmod(time*1.45+m*0.215,1)
   var col=Color("ffd45b" if p else "e0aaff")
   col.a=(1-b)*h
   draw_rect(Rect2(80+sin(m*73)*52,y-b*100,2,3),col)
  if extent()>0:
   var k=(f-30)%16
   var x=116 if j==2 else 122
   var height=84-p*4 if j==2 else 77-p*3
   var cell=Vector2(k%4*864,(k>>2)*104)
   var top=y-height-52
   var end=116+fire_length()
   # First stretch, clipped at the tip of the fire.
   var w=minf(960-x,end-x)
   if w>0: draw_texture_rect_region(FX[p],Rect2(x,top,w,104),Rect2(cell,Vector2(864*w/(960-x),104)))
   # Then the last 600 px of the cell, mirrored first so the seams match.
   for r in 2:
    var from=960+REPEAT*r
    var part=clampf(end-from,0,REPEAT)
    if part<=0: break
    if r==0: draw_texture_rect_region(FX[p],Rect2(from,top,-part,104),Rect2(cell+Vector2(864-part,0),Vector2(part,104)))
    else: draw_texture_rect_region(FX[p],Rect2(from,top,part,104),Rect2(cell+Vector2(864-REPEAT,0),Vector2(part,104)))
   if j>=2:
    # Ribbon over the core, exact 844 width from the mouth; its last 600 px repeat like the core.
    var rc=Vector2(k%4*844,(k>>2)*104)
    var rw=minf(844,end-116)
    if rw>0: draw_texture_rect_region(RIBBON[p],Rect2(116,top,rw,104),Rect2(rc,Vector2(rw,104)))
    for r in 2:
     var from=960+REPEAT*r
     var part=clampf(end-from,0,REPEAT)
     if part<=0: break
     if r==0: draw_texture_rect_region(RIBBON[p],Rect2(from,top,-part,104),Rect2(rc+Vector2(844-part,0),Vector2(part,104)))
     else: draw_texture_rect_region(RIBBON[p],Rect2(from,top,part,104),Rect2(rc+Vector2(844-REPEAT,0),Vector2(part,104)))
    # Dragon head: nose on the real tip of the fire, never past it.
    var hk=int(time*16)%8
    draw_texture_rect_region(HEAD[p],Rect2(end-316,top,320,104),Rect2(hk%4*320,(hk>>2)*104,320,104))
