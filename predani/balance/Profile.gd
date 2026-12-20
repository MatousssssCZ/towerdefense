extends RefCounted
# Optional runtime interface. Pass the original raw data and geometry used by Tune.
const MODES=["easy","normal","hard"]
var matrix:Dictionary={}
var tuned:=false
var level:=1
var streak:=0
var active:=false
func configure(raw:String,geo:String,proposal:Dictionary,mode:="normal")->bool:
 var game=JSON.parse_string(raw)
 level=maxi(0,MODES.find(mode)) if mode in MODES else 1
 streak=0
 active=false
 tuned=false
 matrix={}
 var n=game.waves.size()
 for key in MODES:
  var vals=[]
  vals.resize(n)
  vals.fill(game.difficulty_hp[key])
  matrix[key]=vals
 if proposal.get("approved",false)!=true or proposal.get("fingerprint","")!=(raw+geo).sha256_text():return false
 var values=proposal.get("hp_by_wave",{})
 if not values is Dictionary:return false
 for key in MODES:
  if not values.get(key) is Array or values[key].size()!=n:return false
  for x in values[key]:
   if not (x is int or x is float) or not is_finite(x) or x<0.4 or x>3:return false
 for i in n:
  if not (values.easy[i]<values.normal[i] and values.normal[i]<values.hard[i]):return false
 matrix=values.duplicate(true)
 tuned=true
 return true
func begin()->String:
 active=true
 return MODES[level]
func spawn_hp(base:int,wave_number:int)->int:
 var curve=matrix[MODES[level]]
 assert(wave_number>=1 and wave_number<=curve.size())
 return maxi(1,roundi(base*curve[wave_number-1]))
# Invoke once per completed match. Never change live enemies.
func finish(won:bool,lives:int,maximum:int,automatic:=false,abandoned:=false)->String:
 if not active:return MODES[level]
 active=false
 if not automatic:
  streak=0
  return MODES[level]
 if abandoned or maximum<=0:return MODES[level]
 if not won:streak=mini(0,streak)-1
 elif lives>=0.65*maximum:streak=maxi(0,streak)+1
 else:streak=0
 if absi(streak)>=2:
  level=clampi(level+signi(streak),0,2)
  streak=0
 return MODES[level]
