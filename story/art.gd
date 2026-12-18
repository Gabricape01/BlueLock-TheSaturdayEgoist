extends RefCounted
const VOICES=preload("res://art/voices.webp")
const INK=preload("res://art/ink.webp")
const BLOCK=preload("res://art/places.webp")
const GATE=preload("res://art/gate.webp")
# Chapter 00: each illustrated moment has its own local resource.
const CH00_PANELS=[
	"res://art/ch00/01_campetto.webp",
	"res://art/ch00/02_sette_gol.webp",
	"res://art/ch00/03_occasione_persa.webp",
	"res://art/ch00/04_notifica.webp",
	"res://art/ch00/05_convocazione.webp",
	"res://art/ch00/06_amici.webp",
	"res://art/ch00/07_decisione.webp",
	"res://art/ch00/08_navetta.webp",
	"res://art/ch00/09_ingresso.webp",
	"res://art/ch00/10_ego_monitor.webp",
	"res://art/ch00/11_analisi.webp",
	"res://art/ch00/12_ego_sfida.webp",
	"res://art/ch00/13_isagi.webp",
	"res://art/ch00/14_rin.webp",
	"res://art/ch00/15_gabbia.webp"
]
const CH01_PANELS=["res://art/ch01/01_sirena.webp","res://art/ch01/02_rivalita.webp"]
const CH02_PANELS=["res://art/ch02/01_triangolazione.webp","res://art/ch02/02_squadre.webp"]
const CH03_PANELS=["res://art/ch00/03_occasione_persa.webp","res://art/ch03/01_tiro_diretto.webp"]
const CH04_PANELS=["res://art/ch04/01_lavagna.webp","res://art/ch04/02_punto_cieco.webp","res://art/ch04/03_reazione_chimica.webp"]
const PLACES=["campetto","cancello_campetto","ascensore","gabbia","spogliatoi","sala_video","campo","arena","dormitorio","palestra","tunnel","stadio","ufficio","mensa","corridoio","ingresso"]
const ROOMS=[8,9,13,4,5,6,10,7]
const PANELS=[[1,6,5],[5,7,4],[4,7,0],[7,4,1],[5,7,4],[1,5,0],[4,7,0],[6,1,6]]
const PAPER=Color("f1f5fb")
const BLACK=Color("081629")
const BLUE=Color("1546e9")

static func tile(sheet:Texture2D,index:int)->AtlasTexture:
	var count:=3 if sheet==INK or sheet==VOICES else 4
	var cell:=sheet.get_size()/count
	var origin:=Vector2(index%count,floori(float(index)/count))*cell
	var image:=AtlasTexture.new()
	image.atlas=sheet
	image.region=Rect2(origin.round()+Vector2(5,5),cell.floor()-Vector2(10,10))
	image.filter_clip=true
	return image

static func place(name:String)->Texture2D:
	var i:=PLACES.find(name)
	return tile(BLOCK,i if i>=0 else 15)

static func art(parent:Control,tex:Texture2D,x,y,w,h)->TextureRect:
	var rect:=TextureRect.new()
	rect.texture=tex
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.position=Vector2(x,y)
	rect.size=Vector2(w,h)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

static func headline(node:Label)->Label:
	var font:=FontVariation.new()
	font.base_font=node.get_theme_font("font")
	font.variation_embolden=0.85
	font.variation_transform=Transform2D(Vector2(0.88,0),Vector2(-0.15,1),Vector2.ZERO)
	node.add_theme_font_override("font",font)
	return node

static func button(b:Button,lit:bool):
	for key in ["normal","hover","pressed","disabled"]:
		var fill:=BLUE if lit else Color("152841")
		if key=="hover": fill=Color("2058eb")
		if key=="pressed": fill=Color("112a70")
		if key=="disabled": fill=Color("38475b")
		var style:=StyleBoxFlat.new()
		style.bg_color=fill
		style.border_width_left=5
		style.border_color=Color("55e4ff") if lit or key=="hover" else Color("567699")
		style.content_margin_left=12
		style.content_margin_right=12
		b.add_theme_stylebox_override(key,style)
	b.add_theme_color_override("font_disabled_color",Color("c4d2e2"))
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

# Menu buttons: slanted, heavy italic, like the title screen. Blue = main action.
static func menu_button(b:Button,lit:bool):
	for key in ["normal","hover","pressed","disabled","focus"]:
		var style:=StyleBoxFlat.new()
		style.skew=Vector2(0.18,0)
		style.content_margin_left=16
		style.content_margin_right=16
		match key:
			"normal": style.bg_color=BLUE if lit else Color(0.04,0.07,0.13,0.94)
			"hover": style.bg_color=Color("2a63f0") if lit else Color("13284a")
			"pressed": style.bg_color=Color("112a70")
			"disabled": style.bg_color=Color(0.07,0.1,0.16,0.92)
			"focus":
				style.draw_center=false
				style.set_border_width_all(2)
				style.border_color=Color("60ecff")
		if key!="focus":
			style.border_width_left=6 if lit else 3
			style.border_width_bottom=0 if lit else 2
			style.border_color=Color("60ecff") if lit or key=="hover" else Color(0.85,0.9,1.0,0.28)
			if key=="disabled": style.border_color=Color(0.5,0.58,0.7,0.3)
		b.add_theme_stylebox_override(key,style)
	b.add_theme_color_override("font_color",Color.WHITE)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("8392a6"))
	var font:=FontVariation.new()
	font.base_font=b.get_theme_font("font")
	font.variation_embolden=0.45
	font.variation_transform=Transform2D(Vector2(0.95,0),Vector2(-0.1,1),Vector2.ZERO)
	b.add_theme_font_override("font",font)
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

# Manga focus lines: thin wedges converging on a point off the page.
static func focus_lines(parent:Control,origin:Vector2,count:int,color:Color,seed_value:int=9):
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var lines:=Node2D.new()
	lines.name="FocusLines"
	parent.add_child(lines)
	for i in count:
		var angle:=rng.randf_range(PI*0.55,PI*1.45)
		var reach:=rng.randf_range(1500.0,2300.0)
		var spread:=rng.randf_range(0.004,0.016)
		var inner:=rng.randf_range(260.0,520.0)
		var wedge:=Polygon2D.new()
		wedge.polygon=PackedVector2Array([origin+Vector2.from_angle(angle)*inner,origin+Vector2.from_angle(angle-spread)*reach,origin+Vector2.from_angle(angle+spread)*reach])
		wedge.color=Color(color,color.a*rng.randf_range(0.35,1.0))
		lines.add_child(wedge)
	return lines
