extends Control
signal play_requested(data: Dictionary)
signal closed
const Library = preload("res://gameplay/scenario_library.gd")
const Pitch = preload("res://interface/scenario_pitch.gd")
var pitch: Pitch
var title_edit: LineEdit
var description_edit: LineEdit
var holder: OptionButton
var receiver: OptionButton
var difficulty: OptionButton
var passes: SpinBox
var goal: CheckBox
var message: Label
var saved_select: OptionButton
var template_select: OptionButton
var saved: Array = []
var slot := -1

func action(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text=text
	b.custom_minimum_size.y=42
	b.pressed.connect(callback)
	return b
func label(parent: Node, words: String, font_size: int=16) -> Label:
	var l := Label.new()
	l.text=words
	l.add_theme_font_size_override("font_size",font_size)
	parent.add_child(l)
	return l
func style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=Color("345d7e")
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: s.set_content_margin(side,12.0)
	return s

func _ready() -> void:
	theme=preload("res://interface/ego_theme.gd").make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color=Color("0a1320")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,16)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	layout.add_theme_constant_override("separation",10)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var heading := label(header,"EGO ENGINE  /  SCENARIO LAB",26)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.modulate=Color("9ce7ff")
	header.add_child(action("Torna al gioco",func(): closed.emit()))
	label(layout,"Posiziona i giocatori sul campo. Configura la missione e provala con il motore reale.")
	var columns := HBoxContainer.new()
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",14)
	layout.add_child(columns)
	pitch=Pitch.new()
	columns.add_child(pitch)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x=420
	panel.add_theme_stylebox_override("panel",style(Color("14263a")))
	columns.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var fields := VBoxContainer.new()
	fields.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("separation",5)
	scroll.add_child(fields)
	label(fields,"CONFIGURAZIONE",19)
	label(fields,"Modello di partenza")
	template_select=OptionButton.new()
	for d in Library.Builtins.DATA: template_select.add_item(d[0])
	fields.add_child(template_select)
	fields.add_child(action("Carica modello / Nuova azione",func(): slot=-1; set_data(Library.from_builtin(template_select.selected))))
	label(fields,"Titolo")
	title_edit=LineEdit.new()
	title_edit.max_length=60
	fields.add_child(title_edit)
	label(fields,"Descrizione obiettivo")
	description_edit=LineEdit.new()
	description_edit.max_length=180
	fields.add_child(description_edit)
	label(fields,"Possessore iniziale")
	holder=OptionButton.new()
	for i in range(3): holder.add_item(Library.NAMES[i])
	holder.item_selected.connect(func(i): pitch.holder=i; pitch.queue_redraw())
	fields.add_child(holder)
	label(fields,"Destinatario obbligatorio")
	receiver=OptionButton.new()
	receiver.add_item("Qualsiasi compagno")
	for i in range(3): receiver.add_item(Library.NAMES[i])
	fields.add_child(receiver)
	var row := HBoxContainer.new()
	fields.add_child(row)
	label(row,"Passaggi minimi")
	passes=SpinBox.new()
	passes.min_value=0
	passes.max_value=10
	passes.custom_minimum_size.x=100
	row.add_child(passes)
	goal=CheckBox.new()
	goal.text="Richiedi gol"
	fields.add_child(goal)
	label(fields,"Difficoltà IA")
	difficulty=OptionButton.new()
	for text in ["Assistita","Standard","Egoista","World Class"]: difficulty.add_item(text)
	fields.add_child(difficulty)
	label(fields,"LIBRERIA LOCALE",19)
	saved_select=OptionButton.new()
	fields.add_child(saved_select)
	var buttons := HBoxContainer.new()
	fields.add_child(buttons)
	buttons.add_child(action("Carica",load_selected))
	buttons.add_child(action("Salva",save_current))
	buttons.add_child(action("Salva copia",func(): slot=-1; save_current()))
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	message=label(footer,"Trascina un giocatore · griglia 0,25 m")
	message.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(action("PROVA AZIONE  →",try_action))
	saved=Library.load_all()
	refresh_library()
	set_data(Library.from_builtin(0))

func set_data(d: Dictionary) -> void:
	title_edit.text=d.name
	description_edit.text=d.description
	holder.select(int(d.holder))
	receiver.select(int(d.receiver)+1)
	passes.value=float(d.passes)
	goal.button_pressed=d.goal
	difficulty.select(int(d.level))
	pitch.set_layout(d.positions,int(d.holder))

func get_data() -> Dictionary:
	return {"version":1,"name":title_edit.text.strip_edges(),"description":description_edit.text,"positions":pitch.positions.duplicate(true),"holder":holder.selected,"receiver":receiver.selected-1,"passes":int(passes.value),"goal":goal.button_pressed,"level":difficulty.selected}

func refresh_library() -> void:
	saved_select.clear()
	for d in saved: saved_select.add_item(d.name)
	if saved.is_empty():
		saved_select.add_item("Nessuna azione salvata")
		saved_select.set_item_disabled(0,true)
func load_selected() -> void:
	var i := saved_select.selected
	if i>=0 and i<saved.size():
		slot=i
		set_data(saved[i])
		message.text="Azione caricata."
func save_current() -> void:
	var d := get_data()
	if not Library.valid(d):
		message.text="Configurazione non valida: controlla titolo, obiettivo e distanza tra giocatori."
		return
	var candidate := saved.duplicate(true)
	var target := slot
	if target>=0 and target<candidate.size(): candidate[target]=d
	else:
		target=candidate.size()
		candidate.append(d)
	if Library.save_all(candidate):
		saved=candidate
		slot=target
		refresh_library()
		saved_select.select(slot)
		message.text="Azione salvata sul dispositivo."
	else: message.text="Salvataggio non riuscito (limite 100 azioni)."
func try_action() -> void:
	var d := get_data()
	if Library.valid(d): play_requested.emit(d)
	else: message.text="Configurazione non valida: controlla titolo, obiettivo e distanza tra giocatori."
