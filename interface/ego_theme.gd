extends RefCounted
const INK := Color("08131f")
const PANEL := Color(0.035,0.077,0.13,0.94)
const CYAN := Color("77e3ff")
const MUTED := Color("a6bdd1")
static func style(bg: Color, edge: Color, radius: int=8, pad: float=10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: s.set_content_margin(side,pad)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size=17
	for kind in ["Button","OptionButton"]:
		t.set_stylebox("normal",kind,style(Color("142b40"),Color("365b78")))
		t.set_stylebox("hover",kind,style(Color("20435b"),CYAN))
		t.set_stylebox("pressed",kind,style(Color("175571"),CYAN))
		t.set_stylebox("disabled",kind,style(Color("111c29"),Color("26384a")))
		t.set_stylebox("focus",kind,style(Color(0,0,0,0),CYAN))
		t.set_color("font_color",kind,Color("e8f4ff"))
		t.set_color("font_disabled_color",kind,Color("64788a"))
	t.set_stylebox("panel","PanelContainer",style(PANEL,Color("34546f")))
	t.set_stylebox("background","ProgressBar",style(Color("152d43"),Color("294761"),4,0))
	t.set_stylebox("fill","ProgressBar",style(Color("36caff"),Color("36caff"),4,0))
	t.set_color("font_color","Label",Color("e4f2ff"))
	return t

static func accent(button: Button) -> void:
	button.add_theme_stylebox_override("normal",style(Color("17627d"),Color("66e5ff")))
	button.add_theme_stylebox_override("hover",style(Color("2483a0"),Color("c7f7ff")))
	button.add_theme_stylebox_override("pressed",style(Color("12475e"),CYAN))
