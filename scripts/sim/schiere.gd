class_name Schiere
extends RefCounted
## How a host is made up. Every general has a character (the doctrine his battles are fought with)
## and an army that suits it; every realm adds its own glory, the soldiers nobody else raises.
## So two lords never look the same on the field. Pure and static.

## what each character wants in his host, as a cycle of roles
const MIX := {
	"carica":   ["cav", "foot", "cav", "foot", "cav", "archer"],
	"muro":     ["hold", "hold", "archer", "hold", "foot", "archer"],
	"martello": ["hold", "archer", "cav", "foot", "archer", "cav"],
	"logorio":  ["archer", "archer", "hold", "archer", "cav", "foot"],
	"riserva":  ["foot", "hold", "archer", "foot", "cav", "foot"],
	"volpe":    ["cav", "archer", "foot", "cav", "archer", "hold"],
	"obliquo":  ["foot", "foot", "cav", "archer", "hold", "foot"],
	"caccia":   ["cav", "cav", "archer", "foot", "cav", "hold"],
}

## the same name always fights the same way: a lord can be learnt
static func doctrine_for(name: String) -> String:
	var keys: Array = MIX.keys()
	return str(keys[absi(hash(name)) % keys.size()])

static func culture(f: String) -> String:
	return str(DB.FACTIONS.get(f, DB.FACTIONS["valdor"])["culture"])

## the troops of a culture that can fill a role
static func of_role(cul: String, role: String) -> Array:
	var out: Array = []
	for u in DB.CULTURES[cul]:
		var d: Dictionary = DB.UNITS[u]
		var fits := false
		match role:
			"cav": fits = d["kind"] == "cav"
			"archer": fits = d["kind"] == "archer"
			"hold": fits = d["kind"] == "foot" and (float(d["anti_cav"]) >= 0.3 or d.has("cover") and float(d["cover"]) < 0.75)
			_: fits = d["kind"] == "foot"
		if fits:
			out.append(u)
	if out.is_empty():
		out = DB.CULTURES[cul].filter(func(u): return DB.UNITS[u]["kind"] == "foot")
	return out

## one more squad for this host
static func squad(f: String, doctrine: String, k: int, rng: RandomNumberGenerator, scale := 1.0, xp := 0) -> Dictionary:
	var mix: Array = MIX.get(doctrine, MIX["martello"])
	var list := of_role(culture(f), str(mix[k % mix.size()]))
	var u: String = list[rng.randi_range(0, list.size() - 1)]
	return {"type": u, "men": maxi(2, int(int(DB.UNITS[u]["men"]) * scale * rng.randf_range(0.75, 1.25))), "xp": xp}

## a lord's host of `squads` squads; `glory` squads of the realm's own soldiers on top
static func host(f: String, doctrine: String, squads: int, rng: RandomNumberGenerator, scale := 1.0, xp_min := 0, xp_max := 2, glory := 0) -> Array:
	var out: Array = []
	var start := rng.randi_range(0, 2)
	for k in squads:
		out.append(squad(f, doctrine, k + start, rng, scale, rng.randi_range(xp_min, xp_max)))
	var g: String = DB.UNIQUE.get(f, "")
	if g != "":
		for k in glory:
			out.append({"type": g, "men": maxi(3, int(int(DB.UNITS[g]["men"]) * scale)), "xp": mini(6, xp_max + 1)})
	return out

## who holds the walls of a settlement: long weapons and shooters, a reserve, the town militia
static func garrison(f: String, t: Dictionary, men: int) -> Array:
	var cul := culture(f)
	var seed := int(t["id"])
	var plan := ["hold", "archer", "foot", "archer", "hold", "militia"]
	var out: Array = []
	var g: String = DB.UNIQUE.get(f, "")
	# a capital is held by the realm's best
	if g != "" and str(t.get("capital", "")) == f:
		var n := mini(maxi(3, men / 4), int(DB.UNITS[g]["men"]) * 2)
		out.append({"type": g, "men": n, "xp": 3})
		men -= n
	var k := 0
	while men > 0:
		var role: String = plan[(k + seed) % plan.size()]
		var u := "militia"
		if role != "militia":
			var list := of_role(cul, role)
			u = list[(seed + k / 2) % list.size()]
		var n := mini(men, int(DB.UNITS[u]["men"]))
		out.append({"type": u, "men": n, "xp": 1})
		men -= n
		k += 1
	return out

# ---------------------------------------------------------------- the glories of the realms
## the soldiers of glory a settlement can raise ("" if none): only a capital, whoever holds it
static func glory_of(t: Dictionary) -> String:
	return str(DB.UNIQUE.get(str(t.get("capital", "")), ""))

## they follow you only with a bond with whoever holds their city, or a name that opens doors
static func glory_open(c: Campaign, t: Dictionary) -> bool:
	var f: String = t["f"]
	return f == "player" or f == c.vassal_of or str(c.contract.get("f", "")) == f or int(c.rep.get(f, 0)) >= 20 or c.renown >= 150

const GLORY_LOCK := "Seguono solo chi ha un legame col regno (condotta, giuramento, buoni rapporti) o una grande fama."
