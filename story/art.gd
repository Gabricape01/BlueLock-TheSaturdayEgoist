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
