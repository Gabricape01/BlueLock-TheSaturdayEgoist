extends RefCounted
# Chapter 06 scouting, auction and offers. Pure and deterministic: no randomness,
# no rendering. The same profile and levers always produce the same offers.

const LEVERS := ["money", "minutes", "freedom"]
const LEVER_NAMES := ["Ingaggio", "Minuti da titolare", "Libertà di tiro"]
const ROUNDS := 3
const CAP := 9
const MIN_INTEREST := 45
const MIN_OFFERS := 2
# Per club: stat weights for scouting and lever affinity (money, minutes, freedom), 0-3.
const CLUBS := {
	"munchen": {"rival": 3, "skill": 2, "bond": 0, "fit": [3, 1, 2]},
	"manshine": {"rival": 1, "skill": 3, "bond": 1, "fit": [2, 3, 1]},
	"barcha": {"rival": 1, "skill": 2, "bond": 2, "fit": [1, 1, 3]},
	"ubers": {"rival": 0, "skill": 1, "bond": 3, "fit": [2, 2, 2]},
	"paris": {"rival": 3, "skill": 1, "bond": 0, "fit": [3, 2, 1]},
}

static func profile(state: Dictionary) -> Dictionary:
	var flags: Dictionary = state.get("flags", {})
	return {
		"won": bool(flags.get("nel_trial_won", state.get("won", false))),
		"wins": int(state.get("wins", 0)),
		"bond": int(state.get("bond", 0)),
		"rival": int(state.get("rival", 0)),
		"skill": int(state.get("skill", 0)),
		"club": str(flags.get("nel_club_id", "")),
		"master_choice": int(flags.get("nel_master_choice", -1)),
	}

static func interest(club_id: String, p: Dictionary) -> int:
	var w: Dictionary = CLUBS[club_id]
	var value := 30
	value += 14 if p.won else 0
	value += mini(int(p.wins), 6) * 3
	value += 12 if p.club == club_id else 0
	for stat in ["rival", "skill", "bond"]:
		value += mini(int(p[stat]), 8) * int(w[stat])
	if p.master_choice in [0, 1] and p.club == club_id:
		value += 2
	return clampi(value, 10, 99)

# Scouting report: one entry per club, sorted by interest (stable on club order).
static func scouting(p: Dictionary) -> Array:
	var rows: Array = []
	for id in CLUBS:
		rows.append({"id": id, "interest": interest(id, p)})
	rows.sort_custom(func(a, b): return a.interest > b.interest if a.interest != b.interest else CLUBS.keys().find(a.id) < CLUBS.keys().find(b.id))
	return rows

static func grade(value: int) -> String:
	if value >= 80: return "S"
	if value >= 65: return "A"
	if value >= 50: return "B"
	if value >= 35: return "C"
	return "D"

# Replays the auction from the chosen levers (indices into LEVERS).
static func auction(p: Dictionary, levers: Array) -> Array:
	var rows: Array = scouting(p)
	var offers: Array = []
	for i in rows.size():
		var row: Dictionary = rows[i]
		var keep: bool = row.interest >= MIN_INTEREST or i < MIN_OFFERS
		if not keep: continue
		var terms := [1, 1, 1]
		var fit: Array = CLUBS[row.id].fit
		for lever in levers:
			var index := int(lever)
			if index < 0 or index >= LEVERS.size(): continue
			var raise := 1 + int(row.interest / 40)
			if int(fit[index]) >= 2: raise += 1
			terms[index] = mini(CAP, int(terms[index]) + raise)
		var total: int = int(terms[0]) + int(terms[1]) + int(terms[2]) + int(row.interest / 10)
		offers.append({"id": row.id, "interest": row.interest, "money": terms[0], "minutes": terms[1], "freedom": terms[2], "value": total})
	offers.sort_custom(func(a, b): return a.value > b.value if a.value != b.value else a.interest > b.interest)
	return offers

static func salary(terms: int) -> int:
	return 40 + terms * 35

static func minutes_percent(terms: int) -> int:
	return 20 + terms * 8

static func find_offer(offers: Array, id: String) -> Dictionary:
	for offer in offers:
		if offer.id == id: return offer
	return {}
