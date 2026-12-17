extends SceneTree
# Story played entirely as Rhythm: every chapter track, minimum levels,
# the two-star gate and the Ego abilities bought with XP.
const RHYTHM := preload("res://story/minigames/rhythm.gd")
var errors := 0
var a

func check(ok: bool, desc: String) -> void:
	print(("PASS " if ok else "FAIL ") + desc)
	if not ok: errors += 1

func _initialize() -> void:
	call_deferred("run")

func make(id: String, lvl: int, ego: Array = []):
	var r = RHYTHM.new()
	r.ego = ego
	r.setup(a.minigame_data("rhythm", id), false, 0.0, lvl)
	return r

# Legacy call-and-response chart (no story track uses it any more).
func calls_chart():
	var r = RHYTHM.new()
	var notes := []
	for k in 6:
		notes.append({"b": 4.0 + k * 4.0, "side": "L" if k % 2 == 0 else "R", "type": "call"})
		notes.append({"b": 4.5 + k * 4.0, "side": "R", "type": "call"})
		notes.append({"b": 6.0 + k * 4.0, "side": "L" if k % 2 == 0 else "R"})
		notes.append({"b": 6.5 + k * 4.0, "side": "R"})
	r.setup({"id": "t_calls", "bpm": 120, "rival": "bachira", "notes": notes, "phases": [{"b": 0, "name": "Botta e risposta", "intro": "", "scroll": 1.6}]}, false, 0.0, 1)
	return r

func first(r, type: String) -> Dictionary:
	for n in r.notes:
		if n.type == type: return n
	return {}

func run() -> void:
	a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://story_rhythm_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.slow = true
	a.fresh()
	# Every chapter has a track; chapter 06 has one per club plus Kaiser.
	for ch in 8:
		a.state.ch = ch
		if ch == 6:
			for k in a.NEL.data.size():
				a.state.pick = k
				check(not a.minigame_data("rhythm", a.story_track()).is_empty(), "club track " + a.story_track())
			a.state.flags["nel_duel"] = true
			check(a.story_track() == "ch06_kaiser" and a.story_stars_key() == "stars_kaiser6", "Kaiser duel track")
			a.state.flags.erase("nel_duel")
			a.state.pick = 0
		var id: String = a.story_track()
		var data: Dictionary = a.minigame_data("rhythm", id)
		check(not data.is_empty() and int(data.get("chapter", -1)) == ch, "chapter %d track %s" % [ch, id])
		var r = make(id, a.MIN_LEVEL[ch])
		r.autoplay()
		check(r.done and r.stats.stars == 3 and r.stats.miss == 0, "perfect run %s at %s" % [id, RHYTHM.LEVEL_NAMES[a.MIN_LEVEL[ch]]])
		r.free()
	# Minimum level rises: no Facile from chapter 04, chapter 07 only World Class.
	a.rhythm_level = 0
	for ch in 8:
		a.state.ch = ch
		check(a.story_level() == a.MIN_LEVEL[ch], "chapter %d minimum level %d" % [ch, a.MIN_LEVEL[ch]])
	check(a.MIN_LEVEL[4] == 1 and a.MIN_LEVEL[7] == 3, "curve: Normale from 04, World Class finale")
	a.rhythm_level = 2
	a.state.ch = 7
	check(a.story_level() == 3, "finale ignores a lower choice")
	a.state.ch = 2
	check(a.story_level() == 2, "player can still choose harder")
	# Two-star gate on the story end panel.
	var gate = make("ch02_terzo_uomo", 1)
	gate.story_mode = true
	gate.pass_stars = a.PASS_STARS
	root.add_child(gate)
	gate.complete()
	await process_frame
	check(gate.end_panel.has_node("Gate") and not gate.end_panel.has_node("Continue"), "zero stars: Continue hidden")
	gate.restart()
	gate.autoplay()
	await process_frame
	check(gate.end_panel.has_node("Continue"), "three stars: Continue shown")
	gate.queue_free()
	# Pause shows the star goals.
	var pz = make("ch01_varchi", 1)
	pz.story_mode = true
	pz.pass_stars = 2
	root.add_child(pz)
	pz.toggle_pause()
	var goals: String = pz.pause_panel.get_node("Objectives").text
	check(goals.contains("★★★") and goals.contains("92%") and goals.contains("Zero errori") and goals.contains("servono ★★"), "pause lists the star goals")
	pz.queue_free()
	# Bachira's call: tapping the gold rings is an error.
	var cr = calls_chart()
	cr.pressure_on = false
	var call: Dictionary = cr.calls[0]
	cr.advance(call.t - cr.t)
	var miss0: int = cr.stats.miss
	cr.press(cr.thumb_for(call.side, call.t))
	check(call.touched and cr.stats.calls_hit == 1 and cr.stats.miss == miss0 + 1 and cr.stats.combo == 0, "tapping a call counts as an error")
	cr.press(cr.thumb_for(call.side, call.t))
	check(cr.stats.calls_hit == 1, "a call is punished once")
	cr.free()
	var spam = calls_chart()
	spam.autoplay()
	var clean_acc: float = spam.accuracy()
	spam.free()
	var spam2 = calls_chart()
	spam2.pressure_on = false
	for c in spam2.calls:
		if c.t > spam2.t: spam2.advance(c.t - spam2.t)
		spam2.press(spam2.thumb_for(c.side, c.t))
		spam2.release(spam2.thumb_for(c.side, c.t))
	spam2.autoplay()
	check(spam2.stats.calls_hit == spam2.calls.size() and spam2.accuracy() < clean_acc and spam2.stats.stars < 3, "spamming the calls costs stars")
	spam2.free()
	# Ego abilities: XP unlocks, slots, equip from the briefing.
	a.state.ch = 2
	a.state.stage = "brief"
	a.state.xp = 0
	a.briefing()
	check(a.layer.has_node("BriefEgo"), "briefing opens the Ego abilities")
	a.ego_screen()
	check(a.page == "ego" and a.layer.get_node("Ego_vita").disabled, "no XP: abilities locked")
	a.toggle_ego("vita")
	check(a.equipped_ego().is_empty(), "locked ability cannot be equipped")
	a.state.xp = 150
	a.toggle_ego("vita")
	check(a.equipped_ego() == ["vita"], "Seconda vita equipped")
	a.toggle_ego("meta")
	check(a.equipped_ego() == ["meta"], "one slot before chapter 05: swap")
	a.toggle_ego("corpo")
	check(a.equipped_ego() == ["meta"], "Corpo a corpo needs 200 XP")
	a.state.ch = 5
	a.toggle_ego("vita")
	check(a.equipped_ego().size() == 2, "two slots from chapter 05")
	a.state.ch = 4
	check(a.equipped_ego().size() == 1, "extra slot ignored before chapter 05")
	a.state.ch = 5
	a.state.stage = "play"
	a.state.flags["u20_intro_seen"] = true
	a.play_task()
	check(a.page == "rhythm" and a.minigame.ego.has("meta") and a.minigame.ego.has("vita"), "story track receives equipped abilities")
	check(a.minigame.has_node("Meta"), "META button on the HUD")
	a.remove_minigame()
	# Ego effects inside the Rhythm judge.
	var base = make("ch01_varchi", 2)
	var life = make("ch01_varchi", 2, ["vita"])
	check(life.pressure_limit() == base.pressure_limit() + 1, "Seconda vita: one more error")
	var meta = make("ch01_varchi", 2, ["meta"])
	meta.advance(1.0)
	var t0: float = meta.t
	check(meta.use_meta(), "Metavisione activates")
	meta.advance(1.0)
	check(absf(meta.t - t0 - RHYTHM.META_SPEED) < 0.001, "Metavisione slows time to 75%")
	meta.advance(2.5)
	meta.advance(1.0)
	check(meta.meta_left == 0.0 and absf(meta.t - t0 - (3.0 * RHYTHM.META_SPEED + 0.5 + 1.0)) < 0.001, "Metavisione lasts 3 s")
	check(not meta.use_meta(), "Metavisione once per song")
	meta.restart()
	check(meta.use_meta(), "Metavisione available again on retry")
	check(not base.use_meta(), "Metavisione needs the ability")
	var body = make("ch03_cambi", 2, ["corpo"])
	var plain = make("ch03_cambi", 2)
	var foul: Dictionary = first(body, "foul")
	check(not foul.is_empty(), "ch03 has fouls")
	var gained := []
	for r in [body, plain]:
		r.pressure_on = false
		r.advance(foul.t - r.t)
		var p0: int = r.pressure
		r.press(r.thumb_for(foul.side, foul.t))
		gained.append(r.pressure - p0)
	check(gained[0] == 0 and gained[1] == plain.FOUL_PRESSURE and body.stats.fouls == 1, "Corpo a corpo: first foul free")
	var fast = make("ch01_varchi", 1, ["bomber"])
	var slow = make("ch01_varchi", 1)
	fast.success("OK", Color.WHITE, 100)
	slow.success("OK", Color.WHITE, 100)
	check(fast.flow > slow.flow, "Istinto da bomber: faster Flow")
	for r in [base, life, meta, body, plain, fast, slow]: r.free()
	for slot in ["auto", "manual"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix + slot + ".json"))
	a.queue_free()
	await create_timer(0.15).timeout
	if errors == 0: print("PASS story rhythm: tracks, levels, gate and Ego abilities")
	quit(1 if errors else 0)
