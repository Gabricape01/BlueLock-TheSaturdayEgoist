extends RefCounted
# Reusable character art, independent of backgrounds and dialogue text.
const BOOK=preload("res://story/sprite_manifest.json")
const CELL=Vector2(400,480)
const Art=preload("res://story/art.gd")

static func roster()->Array:
	return BOOK.data.characters.keys()

static func has_pose(character:String,pose:String)->bool:
	if character in BOOK.data.nel_cast: return pose in nel_poses(character)
	return BOOK.data.characters.has(character) and BOOK.data.characters[character].poses.has(pose)

static func poses(character:String)->Array:
	if character in BOOK.data.nel_cast: return nel_poses(character)
	if not BOOK.data.characters.has(character): return []
	return BOOK.data.characters[character].poses.keys()

# NEL cast (chapters 06-07). Each character has a planned pose list in
# nel_poses. Until its atlas exists, every pose shows the single bust from
# art/ch06/nel_cast.png as a placeholder.
static func nel_poses(character:String)->Array:
	var record:Dictionary=BOOK.data.get("nel_poses",{}).get(character,{})
	if record.is_empty(): return ["neutral"]
	return record.poses.keys()

static func nel_atlas_ready(character:String)->bool:
	var record:Dictionary=BOOK.data.get("nel_poses",{}).get(character,{})
	return not record.is_empty() and ResourceLoader.exists(record.atlas,"Texture2D")

static func nel_bust(character:String)->AtlasTexture:
	var slot:int=BOOK.data.nel_cast.find(character)
	var portrait:=AtlasTexture.new()
	portrait.atlas=preload("res://art/ch06/nel_cast.png")
	portrait.region=Rect2((slot%3)*512,512 if slot>=3 else 0,512,500)
	portrait.filter_clip=true
	return portrait

static func region_of(atlas_path:String,coords:Array)->AtlasTexture:
	var source:Texture2D=load(atlas_path)
	if source==null: return null
	var region:=AtlasTexture.new()
	region.atlas=source
	region.region=Rect2(float(coords[0]),float(coords[1]),float(coords[2]),float(coords[3]))
	region.filter_clip=true
	return region

# NEL busts are drawn closer than the Blue Lock cast: transparent margin
# around the cell makes the head smaller, bottom-centered, everywhere.
static func shrink(region:AtlasTexture,factor:float)->AtlasTexture:
	if region==null or factor>=1.0 or factor<=0.0: return region
	var full:=region.region.size/factor
	var spare:=full-region.region.size
	region.margin=Rect2(spare.x*0.5,spare.y,spare.x,spare.y)
	return region

static func texture(character:String,pose:String)->AtlasTexture:
	if character in BOOK.data.nel_cast:
		if not has_pose(character,pose): return null
		if not nel_atlas_ready(character): return nel_bust(character)
		var record:Dictionary=BOOK.data.nel_poses[character]
		return shrink(region_of(record.atlas,record.poses[pose].region),float(BOOK.data.get("nel_scale",1.0)))
	if not has_pose(character,pose): return null
	var record:Dictionary=BOOK.data.characters[character]
	return region_of(record.atlas,record.poses[pose].region)

# Draw a fixed background and independent sprites, using normalized horizontal
# centers. Changing pose does not require a new background or group illustration.
static func compose(parent:Control,background:Texture2D,area:Rect2,actors:Array)->Control:
	var stage:=Control.new()
	stage.name="SpriteStage"
	stage.position=area.position
	stage.size=area.size
	stage.clip_contents=true
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)
	var back:=Art.art(stage,background,0,0,area.size.x,area.size.y)
	back.name="StageBackground"
	for actor in actors:
		var character:String=actor.get("character","")
		var pose:String=actor.get("pose","neutral")
		var art:=texture(character,pose)
		if art==null: continue
		var height:float=area.size.y*float(actor.get("scale",1.0))
		var width:float=height*art.get_width()/art.get_height()
		var x:float=area.size.x*float(actor.get("x",0.5))-width*0.5
		var y:float=area.size.y-height
		var target:Control=stage
		# Ego is transmitted on a screen, never standing physically in the hall.
		if actor.get("monitor",false):
			var monitor:=Control.new()
			monitor.name="MonitorFrame"
			monitor.position=Vector2(area.size.x*0.252,area.size.y*0.085)
			monitor.size=Vector2(area.size.x*0.496,area.size.y*0.48)
			monitor.clip_contents=true
			monitor.mouse_filter=Control.MOUSE_FILTER_IGNORE
			stage.add_child(monitor)
			var plate:=ColorRect.new()
			plate.color=Color(0.025,0.07,0.12,0.94)
			plate.size=monitor.size
			plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
			monitor.add_child(plate)
			target=monitor
			height=monitor.size.y*1.52
			width=height*CELL.x/CELL.y
			x=(monitor.size.x-width)*0.5
			y=2.0
		var node:=Art.art(target,art,x,y,width,height)
		node.name="Sprite_"+character
		node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not actor.get("active",true): node.modulate=Color(0.65,0.70,0.78,1)
	return stage
