class_name DB
extends RefCounted
## Game data: unit types, abilities, cultures, factions. Numbers are tuned here and nowhere else.

# kind: foot | archer | cav | engine ; mesh: which soldier model the renderer uses
# hp/atk/def/dmg/armor: per soldier. ap: share of the armour a blow ignores.
# spd m/s walking (running = x1.6). charge: bonus % on impact. reach: melee reach (m).
# anti_cav: bonus against horsemen (long weapons standing still also stop a charge).
# vs_foot: damage bonus against men on foot. rng/ammo/reload(ticks)/mdmg/pierce: missile.
# men: the usual size of a squad. tier 1..5: how far up the tree. ab: the ability it can call.
# skirm: starts in skirmish mode (keeps its distance by itself). realm: only that realm raises it.
const UNITS := {
	"recruit":     {"kind":"foot","mesh":"recruit","hp":8,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.0,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":15,"upkeep":1,"men":10,"tier":1,"ab":"rally"},
	"militia":     {"kind":"foot","mesh":"militia","hp":10,"atk":3,"def":4,"dmg":4,"ap":0.1,"armor":1,"spd":2.0,"charge":10,"reach":1.6,"anti_cav":0.15,"vs_foot":0.0,"morale":42,"cost":30,"upkeep":1,"men":10,"cover":0.92,"tier":2,"ab":"rally"},
	"archers":     {"kind":"archer","mesh":"archer","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":45,"upkeep":2,"men":8,"rng":130.0,"ammo":24,"reload":38,"mdmg":6,"pierce":0,"tier":2,"ab":"volley"},
	"javelin":     {"kind":"archer","mesh":"javelin","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.5,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":40,"upkeep":1,"men":8,"rng":38.0,"ammo":8,"reload":36,"mdmg":9,"pierce":2,"tier":2,"ab":"skirmish","skirm":true},
	"swords":      {"kind":"foot","mesh":"sword","hp":12,"atk":6,"def":6,"dmg":6,"ap":0.15,"armor":3,"spd":2.1,"charge":20,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":58,"cost":70,"upkeep":2,"men":10,"cover":0.82,"tier":3,"ab":"wall"},
	"spears":      {"kind":"foot","mesh":"spear","hp":12,"atk":4,"def":7,"dmg":5,"ap":0.2,"armor":3,"spd":2.0,"charge":10,"reach":1.9,"anti_cav":0.3,"vs_foot":0.0,"morale":55,"cost":60,"upkeep":2,"men":12,"cover":0.86,"tier":3,"ab":"wall"},
	"macemen":     {"kind":"foot","mesh":"mace","hp":12,"atk":6,"def":4,"dmg":7,"ap":0.75,"armor":3,"spd":2.0,"charge":20,"reach":1.2,"anti_cav":0.1,"vs_foot":0.0,"morale":55,"cost":70,"upkeep":2,"men":10,"tier":3,"ab":"stun"},
	"marines":     {"kind":"foot","mesh":"marine","hp":12,"atk":7,"def":6,"dmg":6,"ap":0.2,"armor":2,"spd":2.5,"charge":30,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":60,"cost":75,"upkeep":2,"men":10,"cover":0.86,"tier":3,"ab":"rush"},
	"xbows":       {"kind":"archer","mesh":"xbow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":2.0,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":46,"cost":80,"upkeep":2,"men":8,"rng":115.0,"ammo":18,"reload":60,"mdmg":10,"pierce":4,"tier":3,"ab":"aim"},
	"longbow":     {"kind":"archer","mesh":"longbow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":85,"upkeep":2,"men":8,"rng":175.0,"ammo":28,"reload":40,"mdmg":8,"pierce":2,"tier":3,"ab":"volley"},
	"handgunners": {"kind":"archer","mesh":"handgun","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":1.9,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":95,"upkeep":3,"men":8,"rng":72.0,"ammo":14,"reload":78,"mdmg":18,"pierce":9,"tier":3,"ab":"salvo"},
	"lightcav":    {"kind":"cav","mesh":"cav","hp":15,"atk":5,"def":4,"dmg":6,"ap":0.2,"armor":2,"spd":5.5,"charge":55,"reach":1.6,"anti_cav":0.0,"vs_foot":0.0,"morale":55,"cost":110,"upkeep":4,"men":6,"tier":3,"ab":"lance"},
	"pikes":       {"kind":"foot","mesh":"pike","hp":12,"atk":5,"def":6,"dmg":6,"ap":0.35,"armor":3,"spd":1.8,"charge":5,"reach":2.9,"anti_cav":0.6,"vs_foot":0.2,"morale":64,"cost":90,"upkeep":3,"men":14,"tier":4,"ab":"brace"},
	"halberds":    {"kind":"foot","mesh":"halberd","hp":13,"atk":7,"def":5,"dmg":8,"ap":0.55,"armor":4,"spd":1.9,"charge":15,"reach":2.1,"anti_cav":0.4,"vs_foot":0.0,"morale":66,"cost":100,"upkeep":3,"men":10,"tier":4,"ab":"hook"},
	"twohanders":  {"kind":"foot","mesh":"zweihander","hp":13,"atk":8,"def":4,"dmg":10,"ap":0.4,"armor":3,"spd":2.0,"charge":25,"reach":1.9,"anti_cav":0.1,"vs_foot":0.35,"morale":68,"cost":115,"upkeep":3,"men":9,"tier":4,"ab":"whirl"},
	"rotellieri":  {"kind":"foot","mesh":"rotella","hp":14,"atk":8,"def":8,"dmg":7,"ap":0.2,"armor":4,"spd":2.2,"charge":25,"reach":1.2,"anti_cav":0.05,"vs_foot":0.15,"morale":68,"cost":110,"upkeep":3,"men":9,"cover":0.68,"tier":4,"ab":"wall"},
	"pavesari":    {"kind":"archer","mesh":"pavise","hp":11,"atk":3,"def":6,"dmg":4,"ap":0.1,"armor":4,"spd":1.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"cost":115,"upkeep":3,"men":8,"rng":120.0,"ammo":22,"reload":54,"mdmg":11,"pierce":4,"tier":4,"ab":"aim","cover":0.55},
	"mcrossbow":   {"kind":"cav","mesh":"mxbow","hp":13,"atk":4,"def":3,"dmg":5,"ap":0.1,"armor":2,"spd":5.3,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":52,"cost":150,"upkeep":5,"men":5,"rng":90.0,"ammo":16,"reload":58,"mdmg":10,"pierce":3,"tier":4,"ab":"skirmish","skirm":true},
	"stradiots":   {"kind":"cav","mesh":"stradiot","hp":14,"atk":6,"def":5,"dmg":7,"ap":0.2,"armor":1,"spd":6.1,"charge":45,"reach":2.0,"anti_cav":0.1,"vs_foot":0.0,"morale":58,"cost":140,"upkeep":4,"men":6,"rng":32.0,"ammo":5,"reload":30,"mdmg":9,"pierce":2,"tier":4,"ab":"skirmish","skirm":true},
	"knights":     {"kind":"cav","mesh":"knight","hp":20,"atk":8,"def":7,"dmg":9,"ap":0.35,"armor":6,"spd":4.6,"charge":90,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":200,"upkeep":7,"men":5,"tier":4,"ab":"lance"},
	"gendarmi":    {"kind":"cav","mesh":"gendarme","hp":24,"atk":10,"def":9,"dmg":11,"ap":0.45,"armor":8,"spd":4.4,"charge":110,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":88,"cost":300,"upkeep":9,"men":4,"tier":5,"ab":"lance"},
	# the glories of the realms: one each, raised only at home
	"silverguard": {"kind":"foot","mesh":"silverguard","hp":18,"atk":9,"def":9,"dmg":9,"ap":0.55,"armor":7,"spd":1.8,"charge":15,"reach":2.1,"anti_cav":0.45,"vs_foot":0.1,"morale":88,"cost":230,"upkeep":5,"men":8,"cover":0.8,"tier":5,"ab":"wall","realm":"valdor"},
	"brokenlances":{"kind":"foot","mesh":"brokenlance","hp":21,"atk":10,"def":9,"dmg":10,"ap":0.6,"armor":8,"spd":1.8,"charge":25,"reach":1.9,"anti_cav":0.3,"vs_foot":0.1,"morale":86,"cost":240,"upkeep":6,"men":7,"tier":5,"ab":"stun","realm":"serrata"},
	"arsenal":     {"kind":"archer","mesh":"arsenal","hp":15,"atk":7,"def":6,"dmg":7,"ap":0.3,"armor":5,"spd":2.1,"charge":15,"reach":1.3,"anti_cav":0.05,"vs_foot":0.1,"morale":80,"cost":230,"upkeep":5,"men":8,"rng":120.0,"ammo":20,"reload":46,"mdmg":13,"pierce":6,"tier":5,"ab":"aim","realm":"lagune"},
	"thorns":      {"kind":"foot","mesh":"thorns","hp":17,"atk":11,"def":6,"dmg":13,"ap":0.5,"armor":5,"spd":2.0,"charge":35,"reach":2.1,"anti_cav":0.15,"vs_foot":0.4,"morale":90,"cost":240,"upkeep":6,"men":7,"tier":5,"ab":"whirl","realm":"orsini"},
	"aurati":      {"kind":"archer","mesh":"aurato","hp":12,"atk":5,"def":5,"dmg":5,"ap":0.2,"armor":4,"spd":1.9,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":72,"cost":220,"upkeep":5,"men":8,"rng":88.0,"ammo":16,"reload":64,"mdmg":21,"pierce":11,"tier":5,"ab":"salvo","realm":"aurelia"},
	"ironpikes":   {"kind":"foot","mesh":"ironpike","hp":15,"atk":8,"def":8,"dmg":8,"ap":0.45,"armor":6,"spd":1.8,"charge":5,"reach":3.1,"anti_cav":0.75,"vs_foot":0.0,"morale":88,"cost":200,"upkeep":5,"men":10,"tier":5,"ab":"brace","realm":"ferro"},
	"brentacav":   {"kind":"cav","mesh":"brenta","hp":17,"atk":6,"def":6,"dmg":7,"ap":0.25,"armor":4,"spd":5.4,"charge":30,"reach":1.5,"anti_cav":0.0,"vs_foot":0.0,"morale":76,"cost":260,"upkeep":7,"men":5,"rng":100.0,"ammo":20,"reload":46,"mdmg":12,"pierce":5,"tier":5,"ab":"skirmish","skirm":true,"realm":"brenta"},
	"foresters":   {"kind":"archer","mesh":"forester","hp":12,"atk":6,"def":4,"dmg":6,"ap":0.2,"armor":2,"spd":2.4,"charge":15,"reach":1.3,"anti_cav":0.0,"vs_foot":0.0,"morale":76,"cost":210,"upkeep":4,"men":8,"rng":190.0,"ammo":30,"reload":32,"mdmg":11,"pierce":4,"tier":5,"ab":"volley","realm":"selva"},
	"reefmen":     {"kind":"archer","mesh":"reefman","hp":15,"atk":9,"def":7,"dmg":8,"ap":0.35,"armor":4,"spd":2.5,"charge":35,"reach":1.7,"anti_cav":0.2,"vs_foot":0.1,"morale":80,"cost":200,"upkeep":5,"men":8,"rng":42.0,"ammo":10,"reload":32,"mdmg":13,"pierce":5,"cover":0.86,"tier":5,"ab":"skirmish","skirm":false,"realm":"scogli"},
	"guard":       {"kind":"cav","mesh":"knight","hp":22,"atk":9,"def":8,"dmg":9,"ap":0.35,"armor":6,"spd":4.8,"charge":80,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":85,"cost":0,"upkeep":5,"men":4,"tier":4,"ab":"rally"},
	"bandits":     {"kind":"foot","mesh":"bandit","hp":9,"atk":4,"def":3,"dmg":4,"ap":0.1,"armor":0,"spd":2.3,"charge":20,"reach":1.3,"anti_cav":0.0,"vs_foot":0.0,"morale":35,"cost":0,"upkeep":0,"men":10,"tier":1,"ab":""},
	"brigands":    {"kind":"archer","mesh":"brigand","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":0,"spd":2.3,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":30,"cost":0,"upkeep":0,"men":6,"rng":100.0,"ammo":14,"reload":45,"mdmg":5,"pierce":0,"tier":1,"ab":""},
	# the troops of the far cultures: seven grades-of-the-tree each, and the glory of every realm
	"bor_levy": {"kind":"foot","mesh":"bor_levy","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":0,"spd":2.1,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":38,"cost":18,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"axe"},
	"bor_axes": {"kind":"foot","mesh":"bor_axes","hp":10,"atk":5,"def":4,"dmg":7,"ap":0.4,"armor":1,"spd":2.0,"charge":10,"reach":1.6,"anti_cav":0.15,"vs_foot":0.15,"morale":50,"cost":52,"upkeep":1,"men":10,"cover":0.92,"tier":2,"ab":"rush","glyph":"axe"},
	"bor_hunters": {"kind":"archer","mesh":"bor_hunters","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.7,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":46,"upkeep":1,"men":8,"rng":40.0,"ammo":8,"reload":36,"mdmg":10,"pierce":2,"tier":2,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"javelin"},
	"bor_shields": {"kind":"foot","mesh":"bor_shields","hp":12,"atk":5,"def":8,"dmg":6,"ap":0.15,"armor":3,"spd":2.1,"charge":20,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":62,"cost":78,"upkeep":2,"men":10,"cover":0.7,"tier":3,"ab":"wall","glyph":"shield"},
	"bor_skiers": {"kind":"archer","mesh":"bor_skiers","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":3.4,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":82,"upkeep":2,"men":8,"rng":120.0,"ammo":24,"reload":34,"mdmg":6,"pierce":0,"tier":3,"ab":"skirmish","glyph":"bow"},
	"bor_hearth": {"kind":"foot","mesh":"bor_hearth","hp":15,"atk":8,"def":6,"dmg":9,"ap":0.5,"armor":5,"spd":2.0,"charge":25,"reach":1.9,"anti_cav":0.1,"vs_foot":0.35,"morale":74,"cost":128,"upkeep":3,"men":9,"tier":4,"ab":"whirl","glyph":"axe"},
	"bor_riders": {"kind":"cav","mesh":"bor_riders","hp":18,"atk":7,"def":6,"dmg":9,"ap":0.3,"armor":5,"spd":5.0,"charge":80,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":175,"upkeep":6,"men":5,"tier":4,"ab":"lance","glyph":"horse"},
	"jarlguard": {"kind":"foot","mesh":"jarlguard","hp":19,"atk":9,"def":10,"dmg":8,"ap":0.4,"armor":7,"spd":1.8,"charge":15,"reach":2.1,"anti_cav":0.4,"vs_foot":0.1,"morale":88,"cost":230,"upkeep":5,"men":8,"cover":0.7,"tier":5,"ab":"wall","glyph":"pike","realm":"rovnholm"},
	"bearskins": {"kind":"foot","mesh":"bearskins","hp":20,"atk":11,"def":4,"dmg":12,"ap":0.45,"armor":3,"spd":2.4,"charge":40,"reach":1.9,"anti_cav":0.1,"vs_foot":0.3,"morale":95,"cost":230,"upkeep":6,"men":8,"tier":5,"ab":"whirl","glyph":"axe","realm":"orsmark"},
	"greywolves": {"kind":"archer","mesh":"greywolves","hp":14,"atk":9,"def":5,"dmg":9,"ap":0.1,"armor":2,"spd":3.0,"charge":35,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":88,"cost":215,"upkeep":5,"men":8,"rng":36.0,"ammo":8,"reload":36,"mdmg":12,"pierce":3,"tier":5,"ab":"skirmish","skirm":true,"glyph":"axe","shot":"javelin","realm":"varg"},
	"ste_herder": {"kind":"foot","mesh":"ste_herder","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.3,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":36,"cost":16,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"person"},
	"ste_fieldarch": {"kind":"archer","mesh":"ste_fieldarch","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":42,"upkeep":2,"men":8,"rng":115.0,"ammo":24,"reload":38,"mdmg":6,"pierce":0,"tier":2,"ab":"volley","glyph":"bow"},
	"ste_lightlance": {"kind":"cav","mesh":"ste_lightlance","hp":13,"atk":4,"def":3,"dmg":5,"ap":0.2,"armor":2,"spd":5.8,"charge":45,"reach":1.6,"anti_cav":0.0,"vs_foot":0.0,"morale":55,"cost":85,"upkeep":4,"men":6,"tier":2,"ab":"lance","glyph":"horse"},
	"ste_horsearch": {"kind":"cav","mesh":"ste_horsearch","hp":12,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":6.2,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":52,"cost":125,"upkeep":5,"men":6,"rng":105.0,"ammo":20,"reload":40,"mdmg":7,"pierce":1,"tier":3,"ab":"skirmish","skirm":true,"glyph":"horse","shot":"arrow"},
	"ste_steppebow": {"kind":"archer","mesh":"ste_steppebow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":80,"upkeep":2,"men":8,"rng":150.0,"ammo":28,"reload":36,"mdmg":7,"pierce":2,"tier":3,"ab":"volley","glyph":"bow"},
	"ste_cataphract": {"kind":"cav","mesh":"ste_cataphract","hp":19,"atk":7,"def":7,"dmg":9,"ap":0.35,"armor":6,"spd":4.7,"charge":95,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":195,"upkeep":7,"men":5,"tier":4,"ab":"lance","glyph":"knight"},
	"ste_falcons": {"kind":"cav","mesh":"ste_falcons","hp":15,"atk":5,"def":4,"dmg":5,"ap":0.1,"armor":2,"spd":6.4,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":52,"cost":190,"upkeep":6,"men":5,"rng":118.0,"ammo":24,"reload":34,"mdmg":9,"pierce":2,"tier":4,"ab":"aim","skirm":true,"glyph":"horse","shot":"arrow"},
	"hordeguard": {"kind":"cav","mesh":"hordeguard","hp":22,"atk":10,"def":8,"dmg":10,"ap":0.45,"armor":7,"spd":4.4,"charge":105,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":88,"cost":270,"upkeep":8,"men":4,"tier":5,"ab":"lance","glyph":"knight","realm":"tamerai"},
	"khaneagles": {"kind":"cav","mesh":"khaneagles","hp":17,"atk":6,"def":5,"dmg":6,"ap":0.1,"armor":3,"spd":6.6,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":84,"cost":260,"upkeep":8,"men":5,"rng":125.0,"ammo":26,"reload":30,"mdmg":12,"pierce":4,"tier":5,"ab":"skirmish","skirm":true,"glyph":"horse","shot":"arrow","realm":"qaraun"},
	"mon_levy": {"kind":"foot","mesh":"mon_levy","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.1,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":17,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"spear"},
	"mon_pikes": {"kind":"foot","mesh":"mon_pikes","hp":12,"atk":4,"def":6,"dmg":5,"ap":0.2,"armor":3,"spd":2.0,"charge":10,"reach":2.5,"anti_cav":0.45,"vs_foot":0.0,"morale":55,"cost":62,"upkeep":2,"men":12,"cover":0.86,"tier":2,"ab":"brace","glyph":"pike"},
	"mon_xbow": {"kind":"archer","mesh":"mon_xbow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":2.0,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":46,"cost":70,"upkeep":2,"men":8,"rng":110.0,"ammo":18,"reload":60,"mdmg":10,"pierce":4,"tier":2,"ab":"aim","glyph":"bow","shot":"bolt"},
	"mon_close": {"kind":"foot","mesh":"mon_close","hp":13,"atk":5,"def":6,"dmg":6,"ap":0.35,"armor":3,"spd":1.8,"charge":5,"reach":2.9,"anti_cav":0.6,"vs_foot":0.2,"morale":64,"cost":95,"upkeep":3,"men":14,"tier":3,"ab":"brace","glyph":"pike"},
	"mon_axes": {"kind":"foot","mesh":"mon_axes","hp":13,"atk":7,"def":5,"dmg":8,"ap":0.55,"armor":3,"spd":1.9,"charge":15,"reach":2.1,"anti_cav":0.4,"vs_foot":0.0,"morale":66,"cost":92,"upkeep":3,"men":10,"tier":3,"ab":"hook","glyph":"axe"},
	"mon_heavyxbow": {"kind":"archer","mesh":"mon_heavyxbow","hp":11,"atk":3,"def":6,"dmg":4,"ap":0.1,"armor":4,"spd":1.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"cost":130,"upkeep":3,"men":8,"cover":0.55,"rng":125.0,"ammo":22,"reload":66,"mdmg":13,"pierce":6,"tier":4,"ab":"aim","glyph":"bow","shot":"bolt"},
	"mon_riders": {"kind":"cav","mesh":"mon_riders","hp":17,"atk":8,"def":7,"dmg":9,"ap":0.35,"armor":5,"spd":4.9,"charge":75,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":170,"upkeep":7,"men":5,"tier":4,"ab":"lance","glyph":"knight"},
	"ironsquare": {"kind":"foot","mesh":"ironsquare","hp":17,"atk":8,"def":9,"dmg":8,"ap":0.45,"armor":7,"spd":1.8,"charge":5,"reach":3.0,"anti_cav":0.8,"vs_foot":0.0,"morale":92,"cost":235,"upkeep":6,"men":10,"tier":5,"ab":"brace","glyph":"pike","realm":"pietralta"},
	"des_levy": {"kind":"foot","mesh":"des_levy","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.2,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":17,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"sword"},
	"des_dunes": {"kind":"foot","mesh":"des_dunes","hp":10,"atk":4,"def":4,"dmg":5,"ap":0.2,"armor":3,"spd":2.5,"charge":10,"reach":1.9,"anti_cav":0.25,"vs_foot":0.0,"morale":55,"cost":48,"upkeep":2,"men":12,"cover":0.86,"tier":2,"ab":"rally","glyph":"spear"},
	"des_slings": {"kind":"archer","mesh":"des_slings","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.5,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":40,"upkeep":1,"men":8,"rng":75.0,"ammo":20,"reload":32,"mdmg":6,"pierce":0,"tier":2,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"bolt"},
	"des_sabres": {"kind":"foot","mesh":"des_sabres","hp":12,"atk":7,"def":5,"dmg":7,"ap":0.2,"armor":2,"spd":2.4,"charge":28,"reach":1.2,"anti_cav":0.0,"vs_foot":0.2,"morale":58,"cost":76,"upkeep":2,"men":10,"cover":0.82,"tier":3,"ab":"rush","glyph":"sword"},
	"des_camels": {"kind":"cav","mesh":"des_camels","hp":17,"atk":5,"def":4,"dmg":6,"ap":0.2,"armor":2,"spd":5.2,"charge":60,"reach":1.6,"anti_cav":0.0,"vs_foot":0.0,"morale":55,"cost":135,"upkeep":4,"men":5,"tier":3,"ab":"lance","glyph":"horse"},
	"des_fire": {"kind":"archer","mesh":"des_fire","hp":10,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":120,"upkeep":3,"men":6,"rng":40.0,"ammo":10,"reload":70,"mdmg":17,"pierce":5,"tier":4,"ab":"salvo","glyph":"fire","shot":"ball"},
	"des_veiled": {"kind":"cav","mesh":"des_veiled","hp":16,"atk":8,"def":5,"dmg":8,"ap":0.25,"armor":3,"spd":5.9,"charge":80,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":165,"upkeep":7,"men":5,"tier":4,"ab":"lance","glyph":"knight"},
	"sapphirelances": {"kind":"cav","mesh":"sapphirelances","hp":20,"atk":9,"def":7,"dmg":10,"ap":0.45,"armor":6,"spd":5.0,"charge":100,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":88,"cost":255,"upkeep":8,"men":4,"tier":5,"ab":"lance","glyph":"horse","realm":"sahrim"},
	"sultanbows": {"kind":"cav","mesh":"sultanbows","hp":16,"atk":5,"def":4,"dmg":5,"ap":0.1,"armor":3,"spd":5.4,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":84,"cost":245,"upkeep":7,"men":5,"rng":100.0,"ammo":22,"reload":34,"mdmg":11,"pierce":3,"tier":5,"ab":"skirmish","skirm":true,"glyph":"horse","shot":"arrow","realm":"azhara"},
	"sav_levy": {"kind":"foot","mesh":"sav_levy","hp":9,"atk":3,"def":2,"dmg":4,"ap":0.0,"armor":0,"spd":2.4,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":15,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"spear"},
	"sav_jav": {"kind":"archer","mesh":"sav_jav","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.5,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":42,"upkeep":1,"men":8,"rng":42.0,"ammo":9,"reload":36,"mdmg":10,"pierce":2,"tier":2,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"javelin"},
	"sav_runners": {"kind":"foot","mesh":"sav_runners","hp":9,"atk":4,"def":3,"dmg":5,"ap":0.1,"armor":1,"spd":3.2,"charge":25,"reach":1.6,"anti_cav":0.15,"vs_foot":0.0,"morale":42,"cost":44,"upkeep":1,"men":10,"cover":0.92,"tier":2,"ab":"rush","glyph":"run"},
	"sav_shields": {"kind":"foot","mesh":"sav_shields","hp":12,"atk":4,"def":8,"dmg":5,"ap":0.2,"armor":2,"spd":2.0,"charge":10,"reach":1.6,"anti_cav":0.3,"vs_foot":0.0,"morale":55,"cost":70,"upkeep":2,"men":12,"cover":0.6,"tier":3,"ab":"wall","glyph":"shield"},
	"sav_archers": {"kind":"archer","mesh":"sav_archers","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":70,"upkeep":2,"men":8,"rng":120.0,"ammo":24,"reload":38,"mdmg":7,"pierce":1,"tier":3,"ab":"volley","glyph":"bow"},
	"sav_lions": {"kind":"foot","mesh":"sav_lions","hp":15,"atk":8,"def":6,"dmg":8,"ap":0.55,"armor":3,"spd":2.6,"charge":15,"reach":2.0,"anti_cav":0.4,"vs_foot":0.0,"morale":75,"cost":110,"upkeep":3,"men":10,"tier":4,"ab":"whirl","glyph":"spear"},
	"sav_elephants": {"kind":"cav","mesh":"sav_elephants","hp":45,"atk":9,"def":7,"dmg":14,"ap":0.5,"armor":5,"spd":3.8,"charge":120,"reach":2.0,"anti_cav":0.0,"vs_foot":0.0,"morale":78,"cost":260,"upkeep":8,"men":2,"tier":4,"ab":"lance","glyph":"knight"},
	"livingtowers": {"kind":"cav","mesh":"livingtowers","hp":60,"atk":10,"def":8,"dmg":15,"ap":0.5,"armor":7,"spd":3.6,"charge":135,"reach":2.0,"anti_cav":0.0,"vs_foot":0.0,"morale":92,"cost":340,"upkeep":10,"men":2,"rng":60.0,"ammo":16,"reload":44,"mdmg":9,"pierce":2,"tier":5,"ab":"lance","glyph":"knight","shot":"arrow","realm":"uzumbe"},
	"hidewall": {"kind":"foot","mesh":"hidewall","hp":17,"atk":8,"def":10,"dmg":8,"ap":0.2,"armor":4,"spd":2.0,"charge":10,"reach":1.8,"anti_cav":0.4,"vs_foot":0.0,"morale":88,"cost":225,"upkeep":5,"men":9,"cover":0.5,"tier":5,"ab":"wall","glyph":"shield","realm":"zambari"},
	"for_levy": {"kind":"foot","mesh":"for_levy","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.4,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":15,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"sword"},
	"for_blow": {"kind":"archer","mesh":"for_blow","hp":7,"atk":2,"def":2,"dmg":3,"ap":0.1,"armor":0,"spd":2.7,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":44,"upkeep":1,"men":8,"rng":45.0,"ammo":18,"reload":28,"mdmg":5,"pierce":0,"tier":2,"ab":"skirmish","skirm":true,"glyph":"bow","shot":"bolt"},
	"for_bamboo": {"kind":"foot","mesh":"for_bamboo","hp":10,"atk":5,"def":3,"dmg":6,"ap":0.15,"armor":1,"spd":2.5,"charge":25,"reach":1.6,"anti_cav":0.15,"vs_foot":0.0,"morale":42,"cost":46,"upkeep":1,"men":10,"cover":0.92,"tier":2,"ab":"rush","glyph":"sword"},
	"for_ambush": {"kind":"archer","mesh":"for_ambush","hp":10,"atk":6,"def":3,"dmg":7,"ap":0.1,"armor":1,"spd":2.9,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":78,"upkeep":1,"men":8,"rng":36.0,"ammo":8,"reload":36,"mdmg":11,"pierce":3,"tier":3,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"javelin"},
	"for_vault": {"kind":"archer","mesh":"for_vault","hp":8,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":80,"upkeep":2,"men":8,"rng":140.0,"ammo":28,"reload":40,"mdmg":8,"pierce":2,"tier":3,"ab":"volley","glyph":"bow"},
	"for_panther": {"kind":"foot","mesh":"for_panther","hp":14,"atk":9,"def":5,"dmg":8,"ap":0.3,"armor":2,"spd":2.8,"charge":40,"reach":1.9,"anti_cav":0.1,"vs_foot":0.3,"morale":68,"cost":118,"upkeep":3,"men":8,"tier":4,"ab":"rush","glyph":"axe"},
	"for_buffalo": {"kind":"cav","mesh":"for_buffalo","hp":22,"atk":7,"def":6,"dmg":9,"ap":0.35,"armor":3,"spd":4.3,"charge":100,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":185,"upkeep":7,"men":4,"tier":4,"ab":"lance","glyph":"knight"},
	"templeguard": {"kind":"foot","mesh":"templeguard","hp":18,"atk":10,"def":8,"dmg":10,"ap":0.55,"armor":6,"spd":1.8,"charge":15,"reach":1.9,"anti_cav":0.2,"vs_foot":0.1,"morale":90,"cost":235,"upkeep":6,"men":8,"cover":0.8,"tier":5,"ab":"stun","glyph":"hammer","realm":"ixcala"},
	"poisonmasters": {"kind":"archer","mesh":"poisonmasters","hp":11,"atk":7,"def":4,"dmg":7,"ap":0.1,"armor":1,"spd":2.9,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":82,"cost":225,"upkeep":5,"men":8,"rng":50.0,"ammo":16,"reload":26,"mdmg":16,"pierce":6,"tier":5,"ab":"aim","skirm":true,"glyph":"bow","shot":"bolt","realm":"vantara"},
	"iso_levy": {"kind":"foot","mesh":"iso_levy","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.2,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":16,"upkeep":1,"men":10,"tier":1,"ab":"rally","glyph":"spear"},
	"iso_marines": {"kind":"foot","mesh":"iso_marines","hp":11,"atk":7,"def":6,"dmg":6,"ap":0.2,"armor":2,"spd":2.5,"charge":30,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":60,"cost":55,"upkeep":2,"men":10,"cover":0.86,"tier":2,"ab":"rush","glyph":"sword"},
	"iso_harpoon": {"kind":"archer","mesh":"iso_harpoon","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.5,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":46,"upkeep":1,"men":8,"rng":34.0,"ammo":8,"reload":36,"mdmg":11,"pierce":3,"tier":2,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"javelin"},
	"iso_boarders": {"kind":"foot","mesh":"iso_boarders","hp":12,"atk":8,"def":5,"dmg":7,"ap":0.2,"armor":2,"spd":2.5,"charge":40,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":60,"cost":82,"upkeep":2,"men":9,"cover":0.86,"tier":3,"ab":"rush","glyph":"sword"},
	"iso_bowmen": {"kind":"archer","mesh":"iso_bowmen","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":62,"upkeep":2,"men":8,"cover":0.85,"rng":105.0,"ammo":24,"reload":36,"mdmg":6,"pierce":0,"tier":3,"ab":"volley","glyph":"bow"},
	"iso_corsairs": {"kind":"foot","mesh":"iso_corsairs","hp":14,"atk":9,"def":6,"dmg":8,"ap":0.2,"armor":3,"spd":2.6,"charge":40,"reach":1.2,"anti_cav":0.05,"vs_foot":0.15,"morale":72,"cost":120,"upkeep":3,"men":8,"cover":0.68,"tier":4,"ab":"rush","glyph":"sword"},
	"iso_guns": {"kind":"archer","mesh":"iso_guns","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":1.9,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":120,"upkeep":3,"men":8,"rng":66.0,"ammo":14,"reload":78,"mdmg":17,"pierce":8,"tier":4,"ab":"salvo","glyph":"fire","shot":"ball"},
	"admiralguard": {"kind":"foot","mesh":"admiralguard","hp":18,"atk":10,"def":8,"dmg":10,"ap":0.15,"armor":5,"spd":2.1,"charge":20,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":90,"cost":235,"upkeep":6,"men":8,"cover":0.82,"tier":5,"ab":"rush","glyph":"sword","realm":"corsari"},
	"pearldivers": {"kind":"archer","mesh":"pearldivers","hp":12,"atk":8,"def":5,"dmg":8,"ap":0.1,"armor":1,"spd":3.1,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":84,"cost":215,"upkeep":5,"men":8,"rng":40.0,"ammo":12,"reload":30,"mdmg":12,"pierce":4,"tier":5,"ab":"skirmish","skirm":true,"glyph":"spear","shot":"javelin","realm":"madrepora"},
	"hoplites": {"kind":"foot","mesh":"hoplites","hp":18,"atk":8,"def":11,"dmg":8,"ap":0.2,"armor":6,"spd":2.0,"charge":10,"reach":2.0,"anti_cav":0.45,"vs_foot":0.0,"morale":88,"cost":235,"upkeep":6,"men":9,"cover":0.6,"tier":5,"ab":"wall","glyph":"shield","realm":"faraglioni"},
}

# The captain (the player's own condottiero or an enemy lord) is a single figure with a bodyguard.
const CAPTAIN := {"kind":"cav","mesh":"captain","hp":90,"atk":11,"def":10,"dmg":12,"ap":0.45,"armor":7,"spd":5.0,"charge":60,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":100,"cost":0,"upkeep":0,"men":1,"tier":5,"ab":""}

# siege engines: the crew are the figures, the machine is drawn around them
const ENGINE_UNITS := {
	"ram":       {"kind":"engine","mesh":"recruit","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":1.1,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":70,"men":12,"tier":1,"ab":"","mhp":900.0},
	"tower":     {"kind":"engine","mesh":"recruit","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":70,"men":12,"tier":1,"ab":"","mhp":1400.0},
	"catapult":  {"kind":"engine","mesh":"militia","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.7,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":6,"tier":1,"ab":"","mhp":420.0,"rng":150.0,"ammo":26,"reload":110},
	"trebuchet": {"kind":"engine","mesh":"militia","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.0,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":8,"tier":1,"ab":"","mhp":520.0,"rng":215.0,"ammo":18,"reload":190},
	"ballista":  {"kind":"engine","mesh":"xbow","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":2,"spd":0.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":4,"tier":1,"ab":"","mhp":240.0,"rng":160.0,"ammo":30,"reload":70},
}

# abilities: called by the captain's order on a platoon; dur and cd in ticks (tenths of a second)
const ABILITIES := {
	"rally":    {"name":"Alle armi", "icon":"cry", "dur":0, "cd":450, "desc":"Il reparto si rincuora: morale e fiato."},
	"wall":     {"name":"Muro di scudi", "icon":"shield", "dur":160, "cd":300, "desc":"Lenti, ma duri davanti e coperti dai tiri."},
	"brace":    {"name":"Istrice", "icon":"spear", "dur":200, "cd":260, "desc":"Piantate le picche: chi carica si infilza."},
	"hook":     {"name":"Uncini", "icon":"axe", "dur":140, "cd":300, "desc":"Disarcionano i cavalieri e aprono le corazze."},
	"stun":     {"name":"Colpi di maglio", "icon":"hammer", "dur":130, "cd":300, "desc":"Ogni colpo stordisce chi lo riceve."},
	"whirl":    {"name":"Mulinello", "icon":"sword", "dur":110, "cd":320, "desc":"Falciano due uomini a colpo e spezzano gli scudi."},
	"rush":     {"name":"All'arrembaggio", "icon":"run", "dur":80, "cd":280, "desc":"Scatto in avanti e urto più forte."},
	"volley":   {"name":"Raffica", "icon":"bow", "dur":120, "cd":320, "desc":"Il doppio delle frecce per qualche istante."},
	"aim":      {"name":"Tiro mirato", "icon":"target", "dur":150, "cd":300, "desc":"Dardi precisi che passano le corazze."},
	"salvo":    {"name":"Salva", "icon":"fire", "dur":50, "cd":300, "desc":"Un tuono di polvere: strage e terrore."},
	"skirmish": {"name":"Scaramuccia", "icon":"retreat", "dur":0, "cd":10, "desc":"Tiene le distanze e colpisce arretrando (acceso o spento)."},
	"lance":    {"name":"Carica a lancia", "icon":"horse", "dur":90, "cd":360, "desc":"Lance basse e sproni: l'urto è devastante."},
}

# cultures: what a realm's armies are made of (lords, garrisons, mercenaries)
const CULTURES := {
	"north": ["militia","spears","pikes","halberds","twohanders","macemen","xbows","longbow","pavesari","lightcav","knights"],
	"south": ["militia","swords","rotellieri","spears","archers","handgunners","lightcav","mcrossbow","knights","gendarmi"],
	"coast": ["militia","swords","marines","javelin","xbows","pavesari","archers","stradiots","halberds","handgunners"],
	"boreali": ["bor_levy","bor_axes","bor_hunters","bor_shields","bor_skiers","bor_hearth","bor_riders"],
	"steppa": ["ste_herder","ste_fieldarch","ste_lightlance","ste_horsearch","ste_steppebow","ste_cataphract","ste_falcons"],
	"monti": ["mon_levy","mon_pikes","mon_xbow","mon_close","mon_axes","mon_heavyxbow","mon_riders"],
	"deserto": ["des_levy","des_dunes","des_slings","des_sabres","des_camels","des_fire","des_veiled"],
	"savana": ["sav_levy","sav_jav","sav_runners","sav_shields","sav_archers","sav_lions","sav_elephants"],
	"foresta": ["for_levy","for_blow","for_bamboo","for_ambush","for_vault","for_panther","for_buffalo"],
	"isole": ["iso_levy","iso_marines","iso_harpoon","iso_boarders","iso_bowmen","iso_corsairs","iso_guns"],
}
# what a town hands out to a stranger: raw recruits and militia, a few shooters; castles one
# trained squad of the realm's speciality. Everything better is made by the captain.
const RECRUITS := {
	"north": {"town": ["recruit","militia","archers"], "castle": ["spears","xbows","macemen"]},
	"south": {"town": ["recruit","militia","javelin"], "castle": ["swords","lightcav","handgunners"]},
	"coast": {"town": ["recruit","javelin","archers"], "castle": ["marines","xbows","swords"]},
	"boreali": {"town": ["bor_levy","bor_axes","bor_hunters"], "castle": ["bor_shields","bor_skiers","bor_hearth"]},
	"steppa": {"town": ["ste_herder","ste_fieldarch","ste_lightlance"], "castle": ["ste_horsearch","ste_steppebow","ste_cataphract"]},
	"monti": {"town": ["mon_levy","mon_pikes","mon_xbow"], "castle": ["mon_close","mon_axes","mon_heavyxbow"]},
	"deserto": {"town": ["des_levy","des_dunes","des_slings"], "castle": ["des_sabres","des_camels","des_fire"]},
	"savana": {"town": ["sav_levy","sav_jav","sav_runners"], "castle": ["sav_shields","sav_archers","sav_lions"]},
	"foresta": {"town": ["for_levy","for_blow","for_bamboo"], "castle": ["for_ambush","for_vault","for_panther"]},
	"isole": {"town": ["iso_levy","iso_marines","iso_harpoon"], "castle": ["iso_boarders","iso_bowmen","iso_corsairs"]},
}
## which smiths a culture's arms resemble (the armoury knows three schools)
const FORGE := {"north": "north", "south": "south", "coast": "coast", "boreali": "north", "monti": "north", "steppa": "south",
	"deserto": "south", "savana": "coast", "foresta": "coast", "isole": "coast"}
const UNIQUE := {"valdor": "silverguard", "serrata": "brokenlances", "lagune": "arsenal", "orsini": "thorns", "aurelia": "aurati",
	"ferro": "ironpikes", "brenta": "brentacav", "selva": "foresters", "scogli": "reefmen",
	"rovnholm": "jarlguard", "orsmark": "bearskins", "varg": "greywolves", "tamerai": "hordeguard", "qaraun": "khaneagles", "pietralta": "ironsquare", "sahrim": "sapphirelances", "azhara": "sultanbows", "uzumbe": "livingtowers", "zambari": "hidewall", "ixcala": "templeguard", "vantara": "poisonmasters", "corsari": "admiralguard", "madrepora": "pearldivers", "faraglioni": "hoplites"}

# fictional realms: id -> name key, culture, color
const FACTIONS := {
	"player":  {"name":"La Compagnia","culture":"south","color":Color(0.16,0.30,0.80)},
	"valdor":  {"name":"Marca di Valdora","culture":"north","color":Color(0.86,0.84,0.78)},
	"serrata": {"name":"Signoria di Serrata","culture":"south","color":Color(0.70,0.18,0.16)},
	"lagune":  {"name":"Repubblica delle Lagune","culture":"coast","color":Color(0.15,0.55,0.50)},
	"orsini":  {"name":"Contea dei Rovi","culture":"north","color":Color(0.45,0.30,0.55)},
	"aurelia": {"name":"Principato d'Aurelia","culture":"south","color":Color(0.86,0.55,0.14)},
	"ferro":   {"name":"Lega di Monteferro","culture":"north","color":Color(0.24,0.28,0.32)},
	"brenta":  {"name":"Ducato di Brentavalle","culture":"south","color":Color(0.55,0.62,0.2)},
	"selva":   {"name":"Contea di Selvascura","culture":"north","color":Color(0.2,0.42,0.24)},
	"scogli":  {"name":"Repubblica di Scogliera","culture":"coast","color":Color(0.2,0.36,0.62)},
	# the realms beyond the sea
	"rovnholm":   {"name":"Casata di Rovnholm","culture":"boreali","color":Color(0.55,0.68,0.80)},
	"orsmark":    {"name":"Regno dell'Orso Bianco","culture":"boreali","color":Color(0.93,0.93,0.96)},
	"varg":       {"name":"Clan del Lupo Grigio","culture":"boreali","color":Color(0.42,0.44,0.50)},
	"tamerai":    {"name":"Orda di Tamerai","culture":"steppa","color":Color(0.72,0.50,0.20)},
	"qaraun":     {"name":"Khanato di Qaraun","culture":"steppa","color":Color(0.30,0.52,0.66)},
	"pietralta":  {"name":"Cantoni di Pietralta","culture":"monti","color":Color(0.62,0.12,0.12)},
	"sahrim":     {"name":"Emirato di Sahrim","culture":"deserto","color":Color(0.16,0.44,0.34)},
	"azhara":     {"name":"Sultanato di Azhara","culture":"deserto","color":Color(0.34,0.20,0.56)},
	"uzumbe":     {"name":"Regno di Uzumbe","culture":"savana","color":Color(0.80,0.32,0.12)},
	"zambari":    {"name":"Lega di Zambari","culture":"savana","color":Color(0.90,0.74,0.22)},
	"ixcala":     {"name":"Città alte di Ixcala","culture":"foresta","color":Color(0.10,0.56,0.46)},
	"vantara":    {"name":"Reame di Vantara","culture":"foresta","color":Color(0.76,0.22,0.46)},
	"corsari":    {"name":"Fratellanza del Maestrale","culture":"isole","color":Color(0.14,0.14,0.16)},
	"madrepora":  {"name":"Signoria di Madrepora","culture":"isole","color":Color(0.92,0.52,0.48)},
	"faraglioni": {"name":"Talassocrazia dei Faraglioni","culture":"isole","color":Color(0.10,0.50,0.70)},
	"bandits": {"name":"Briganti","culture":"south","color":Color(0.30,0.28,0.24)},
}

const REALMS := ["valdor", "serrata", "lagune", "orsini", "aurelia", "ferro", "brenta", "selva", "scogli",
	"rovnholm", "orsmark", "varg", "tamerai", "qaraun", "pietralta", "sahrim", "azhara", "uzumbe", "zambari", "ixcala", "vantara", "corsari", "madrepora", "faraglioni"]
const KINGS := {"valdor": "Marchese Aldobrando", "serrata": "Signore Galeazzo", "lagune": "Doge Ottaviano", "orsini": "Conte Ruggero", "aurelia": "Principessa Matilde", "ferro": "Capitano generale Ezzelino", "brenta": "Duca Lamberto", "selva": "Contessa Ermellina", "scogli": "Gonfaloniere Baldassarre",
	"rovnholm": "Jarl Hakon Manoferma", "orsmark": "Regina Sigrun la Bianca", "varg": "Capoclan Ulfar", "tamerai": "Khan Baraghai", "qaraun": "Khatun Sechen",
	"pietralta": "Landamano Corrado Alpstein", "sahrim": "Emiro Tariq di Sahrim", "azhara": "Sultana Nasira", "uzumbe": "Re Tendai", "zambari": "Regina Amara",
	"ixcala": "Signore Giaguaro Itzal", "vantara": "Rajah Devan", "corsari": "Ammiraglio Morgante", "madrepora": "Dama delle Perle", "faraglioni": "Navarca Eudossia"}
const CASTLE_NAMES := ["Rocca di Sasso", "Castel Merlo", "Torre del Lupo", "Rocca Alta", "Castel Vento", "Forte Spina", "Rocca Grigia", "Castel Fosco", "Torre Bruna", "Rocca d'Aquila", "Castel Lago", "Forte Gelso", "Rocca Spaccata", "Castel Corvo", "Torre Salda", "Rocca Verde", "Castel Ferrato", "Forte del Passo", "Rocca Ombrosa", "Castel Gufo", "Torre Cieca", "Forte Sant'Elmo", "Rocca Rupe", "Castel Brina", "Torre dei Venti", "Rocca Serena", "Castel Pietra", "Forte Lupo"]
const TOWN_NAMES := ["Altamura","Borgoforte","Castelrosso","Dorvilla","Fontegrigia","Lucerna","Montalto","Pietrasanta","Rocca Nera","San Velio","Torrechiara","Valfonda","Vicolungo","Corvara","Ponte d'Oro","Acquaviva","Bellaria","Campomoro","Fiumalbo","Grancia","Lago Scuro","Monterosso","Orvalle","Pescara Vecchia","Roccaforte","Serravalle","Terralba","Vallombrosa","Zara Antica","Belmonte","Aquafredda","Borgo Lauro","Casalvento","Dogana","Faleria","Gualdo","Isola Bella","Lavagnola","Marradi Alta","Nocera Bassa","Ostiglia","Pontremoli Nuova","Querceto","Ripalta","Sassoferro","Tolentana","Urbisaglia","Vallerano","Bracciano Alta","Castiglione","Fano Vecchia","Gemona","Lerici","Mirandola","Novalesa","Ortona","Portolungo","Santa Fiora","Trevignano","Varzi"]
## the names of the places of the far lands (the home land uses TOWN_NAMES and CASTLE_NAMES)
const PLACE_NAMES := {
	"nord": {"towns": ["Hrafnvik","Skarholm","Jotunby","Isfjord","Vetrasund","Bjornheim","Frostavik","Ulvsted","Kaldnes","Snorrabu","Elgsdal","Rimholt","Nordhavn","Tindavik","Svartborg","Haugby","Ravnsey"],
		"castles": ["Forte di Skarn","Torre di Hel","Rocca di Brann","Forte Gunnar","Torre Vindr","Forte di Orm","Rocca Isa","Torre Fenrar","Forte Raudi"]},
	"oriente": {"towns": ["Qarasuv","Tengribal","Altan Orda","Samir Tepe","Koktas","Baishan","Ulan Mergen","Tashkurun","Orkhat","Yelbai","Sarighar","Kharamet","Zhetisu","Alpenfeld","Hochwacht","Steinmatt","Corvasca","Valdighiaccio","Ardenwil","Kumbet"],
		"castles": ["Kurgan Rosso","Forte Ordu","Torre Aral","Rocca del Passo Alto","Kalat Tosh","Forte Khorin","Torre di Selva Bianca","Rocca Gran Cresta","Forte Ulug","Torre Suren","Rocca Nevaia","Forte Baidar"]},
	"mezzogiorno": {"towns": ["Qasr al-Nur","Wadi Sefar","Bir Tamran","Madinat Zahr","Ain Salima","Taghit","Suq al-Rimal","Zerafa","Mirbat","Ouarzin","Kisimba","Ndola Alta","Mwamba","Tabora Rossa","Kibwezi","Lusimbe","Marundi","Chimanga","Njiwa"],
		"castles": ["Ribat Hamra","Kasbah Sirocco","Borj al-Ain","Ribat Nakhil","Kasbah di Pietragialla","Borj Samum","Kraal del Leone","Rocca dei Tamburi","Kraal d'Avorio","Borj Qamar","Kraal del Baobab"]},
	"verde": {"towns": ["Tlalocan","Ixmatl","Coatepa","Yaxhun","Chanteca","Zacualli","Anantapur","Vellora","Sundari","Kalimara","Mandira","Teotlan","Panaji Verde","Rangapur"],
		"castles": ["Piramide del Giaguaro","Forte Naga","Torre Quetzal","Forte Garuda","Torre delle Liane","Forte Ocelot","Torre di Giada","Forte Kirtan"]},
	"maestrale": {"towns": ["Tortuga Nera","Cala Moresca","Porto Sciacallo","Rada del Vento","Approdo Salato"], "castles": ["Fortino del Teschio","Torre della Risacca"]},
	"perle": {"towns": ["Lanikea","Porto Corallo","Atollo Bianco","Moana Alta","Baia Madreperla"], "castles": ["Palizzata di Tiki","Forte Scogliera Rosa"]},
	"levante": {"towns": ["Thalassia","Porto Egeo","Capo Meltemi","Lindoro","Kastelli"], "castles": ["Acropoli Vecchia","Torre del Faro"]},
}

## the names of the nobility of every culture: [men, women, families, title of a man, of a woman]
const NOBLE_NAMES := {
	"boreali": [["Ake","Bjarne","Einar","Gunnar","Halvard","Ivar","Leif","Orm","Rurik","Sten","Torvald","Vidar","Yngve","Arne","Dag","Frode"],
		["Astrid","Bryn","Freydis","Gudrun","Hilda","Inga","Liv","Ragna","Solveig","Thora","Ylva","Eir"],
		["Manoferrea","di Skarvang","Pelle d'Orso","di Hvitfell","Occhio di Corvo","di Langsund","Ascia Rossa","di Vestby","Barbagelo","di Ulfdal","Remo Lungo","di Kaldr"], "Jarl", "Dama"],
	"steppa": [["Arslan","Batu","Chagan","Dorji","Esen","Ganbold","Khulan","Mergen","Nogai","Orda","Subutei","Taban","Ulagan","Yesun","Berke","Qaidu"],
		["Altani","Borte","Checheg","Delger","Khutulun","Narantuya","Oghul","Saran","Toregene","Yulduz","Ayana","Mandukhai"],
		["dei Cavalli Bianchi","del Falco","dell'Arco Teso","del Vento Alto","dei Nove Stendardi","del Lupo Azzurro","delle Acque Amare","del Cielo Eterno","della Sella d'Oro","dei Pozzi","dell'Aquila","dei Cento Fuochi"], "Noyan", "Begum"],
	"monti": [["Aldo","Benedikt","Corrado","Ulrich","Gaudenzio","Ruedi","Walter","Arnoldo","Werner","Jost","Reto","Konrad"],
		["Adelheid","Brida","Gertrud","Mathilde","Ursina","Verena","Seraina","Elsbeth","Anneli","Ladina"],
		["von Alpstein","della Gola","del Ghiacciaio","von Rotfluh","di Val Serena","dei Camosci","von Steinegg","della Cresta","di Pradel","von Hochberg"], "Landamano", "Donna"],
	"deserto": [["Harun","Idris","Jalil","Karim","Malik","Nadir","Rashid","Salim","Tariq","Yusuf","Zayd","Faruq","Hamid","Sinan","Basim","Munir"],
		["Amira","Dalia","Farah","Jamila","Layla","Maryam","Nasira","Rania","Safiya","Zahra","Samar","Hind"],
		["al-Sahri","ibn Qamar","al-Nakhil","dei Pozzi di Sale","al-Rimal","ibn Zahr","del Corallo Rosso","al-Wadi","delle Dune","ibn Sirocco","al-Hadid","delle Carovane"], "Emiro", "Sayyida"],
	"savana": [["Tendai","Chike","Jabari","Kofi","Mosi","Obi","Sefu","Zuberi","Baraka","Dakarai","Enitan","Faraji","Kamau","Lusala"],
		["Amara","Ayana","Eshe","Imani","Nia","Sanaa","Zola","Adaeze","Kesi","Makena","Thandi","Wanjiru"],
		["del Leone","dell'Elefante","dei Tamburi","della Grande Ombra","del Baobab","delle Piogge","del Corno","della Lancia Lunga","dei Pascoli","del Fiume Rosso"], "Induna", "Regina madre"],
	"foresta": [["Itzal","Cuauh","Yaotl","Tenoch","Ahau","Necal","Devan","Arjun","Kiran","Vikram","Nahil","Tepil"],
		["Ixchel","Citlali","Meztli","Nicte","Xochi","Zyanya","Anjali","Devika","Kamala","Tara","Yatzil","Rani"],
		["del Giaguaro","del Serpente Piumato","della Giada","dell'Ara Rossa","delle Liane","del Cacao","della Tigre","del Loto","dell'Ocelot","delle Acque Verdi"], "Signore", "Signora"],
	"isole": [["Morgante","Andreas","Bastiano","Cirillo","Doria","Iason","Keanu","Lorcan","Manoa","Nikos","Ruy","Teodoro"],
		["Eudossia","Leilani","Calipso","Dafne","Irene","Moana","Nerina","Perla","Teodora","Marea","Isabel","Anaïs"],
		["Barbasale","del Corallo","Tre Vele","della Rotta Lunga","Dente di Squalo","dei Faraglioni","Mano di Gomena","della Risacca","Occhio di Faro","delle Perle"], "Capitano", "Capitana"],
}
const LORD_NAMES := ["Ser Ugo","Donna Bice","Ser Lapo","Messer Guido","Ser Manno","Donna Ghita","Ser Nanni","Messer Taddeo","Ser Bindo","Donna Tessa","Ser Corso","Messer Folco","Donna Lapa","Ser Neri","Messer Arrigo","Donna Cia","Ser Vanni","Messer Ranieri","Ser Gherardo","Donna Agnese","Ser Tano","Messer Ubaldo","Ser Bonifazio","Donna Nella"]

## what a soldier of the far cultures is, in a sentence (the sheet of the troop tree)
const UNIT_ABOUT := {
	"bor_levy": "Cacciatori e pescatori col giaccone di pelle e un'ascia da legna: duri come il gelo.",
	"bor_axes": "Asce a due mani sul manico lungo: spaccano gli scudi e le cotte di maglia.",
	"bor_hunters": "Lanciano giavellotti dalla neve alta e spariscono tra gli abeti.",
	"bor_shields": "Il muro di scudi dipinti dei fiordi: spada corta, elmo a calotta e nessun passo indietro.",
	"bor_skiers": "Arcieri su lunghi pattini di legno: tirano, scivolano via e tornano alle spalle.",
	"bor_hearth": "I guerrieri di fiducia del jarl: maglia, ascia da guerra e una parola data.",
	"bor_riders": "Su cavalli irsuti dei ghiacci, con lancia e pelli: la carica che non teme la tormenta.",
	"jarlguard": "La guardia di Rovnholm: elmi cornuti, grandi scudi e ascia lunga. Non si rompono.",
	"bearskins": "I berserker di Orsmark: in pelle d'orso, ebbri di furia e quasi senza armatura.",
	"greywolves": "I cacciatori del clan Varg: pelle di lupo, asce da lancio e un branco che non si vede arrivare.",
	"ste_herder": "Pastori a piedi con coltello e fionda: i cavalli li aspettano dopo.",
	"ste_fieldarch": "Archi corti di corno e tendine: tirano da fermi come da bambini.",
	"ste_lightlance": "Cavalieri senza armatura su pony resistenti: lancia, velocità e nessuna paura delle distanze.",
	"ste_horsearch": "Tirano al galoppo, si voltano in sella e non si lasciano mai prendere.",
	"ste_steppebow": "Archi compositi di lunga gittata: una pioggia fitta da lontano, prima ancora che il nemico veda la polvere.",
	"ste_cataphract": "Cavallo e cavaliere coperti di squame di ferro: una carica che si sente nel terreno.",
	"ste_falcons": "I migliori arcieri a cavallo dell'orda: tiro mirato in piena corsa e frecce che passano la maglia.",
	"hordeguard": "La guardia del Khan di Tamerai: corazza a lamelle, lancia di dodici piedi e stendardo di coda di cavallo.",
	"khaneagles": "Arcieri scelti di Qaraun, con aquile addestrate sul braccio e archi che non sbagliano.",
	"mon_levy": "Pastori e boscaioli dei passi: una picca corta e ginocchia di pietra.",
	"mon_pikes": "Picche lunghe di frassino, schierate nei passi: chi carica si infilza.",
	"mon_xbow": "Tiratori di montagna: la balestra è l'arma dei loro cantoni e la tengono come un figlio.",
	"mon_close": "Il quadrato di picche dei cantoni: otto file di punte e un tamburo che batte il passo.",
	"mon_axes": "Alabarde corte da montagna: tirano giù i cavalieri nelle forre e tengono la strada.",
	"mon_heavyxbow": "Balestre a leva con il piede nella staffa: passano qualunque piastra a cento passi.",
	"mon_riders": "Cavalieri su muli robusti e cavalli di montagna: lenti in pianura, impossibili da fermare in discesa.",
	"ironsquare": "Il nucleo dei cantoni di Pietralta: picche lunghissime in piastra nera. Nessuno li ha mai rotti.",
	"des_levy": "Contadini delle oasi con un turbante e una sciabola da fiera: il sole li ha già temprati.",
	"des_dunes": "Lance leggere e scudi di vimini: corrono sulla sabbia dove i pesanti affondano.",
	"des_slings": "Pietre di fiume lanciate a velocità di freccia: leggeri, rapidi e fastidiosi come le mosche.",
	"des_sabres": "Lame ricurve e mantelli che frusciano: colpiscono veloci e spariscono nella polvere.",
	"des_camels": "Dall'alto della gobba colpiscono con la lancia lunga. I cavalli nemici si spaventano.",
	"des_fire": "Vasi d'argilla pieni di nafta accesa: un'esplosione di fiamme che nessun scudo ferma.",
	"des_veiled": "Cavalieri col volto coperto su destrieri purosangue: velocissimi, spietati e leggermente corazzati.",
	"sapphirelances": "La cavalleria scelta di Sahrim: cammelli bardati di blu, punte di lancia di zaffiro.",
	"sultanbows": "Arcieri su cammello della guardia di Azhara: tirano da sei piedi di altezza e non sbagliano.",
	"sav_levy": "Ragazzi iniziati con lancia corta e scudo di pelle: pieni di fiato e di coraggio.",
	"sav_jav": "Una dozzina di giavellotti a testa e gambe lunghe: lanciano e svaniscono tra l'erba alta.",
	"sav_runners": "Corrono dodici miglia al giorno e arrivano freschi: la prima ondata che sorprende.",
	"sav_shields": "Scudi di pelle alti come un uomo e la lancia corta sotto: il muro più duro della savana.",
	"sav_archers": "Frecce avvelenate e archi di corno d'antilope: colpiscono da una distanza che sembra impossibile.",
	"sav_lions": "I veterani con la criniera di leone sulle spalle: lance lunghe e passo di caccia.",
	"sav_elephants": "Montagne vive con zanne cerchiate di ferro: nessuna linea regge l'urto, nessun cavallo regge l'odore.",
	"livingtowers": "Gli elefanti corazzati del re di Uzumbe: torretta di legno, arcieri sul dorso e un barrito che ferma l'esercito.",
	"hidewall": "La guardia della regina di Zambari: scudi alti due braccia, lance corte e il fiato di cento.",
	"for_levy": "Contadini della giungla col machete: aprono il sentiero e, se serve, anche la battaglia.",
	"for_blow": "Dardi avvelenati da una canna di bambù: un sibilo e l'uomo accanto cade.",
	"for_bamboo": "Lame di bambù indurito e scudi di vimini: leggeri e feroci tra il fogliame.",
	"for_ambush": "Dipinti di verde e fango, immobili per ore: li vedi solo quando hanno già lanciato.",
	"for_vault": "Tirano dalle piattaforme tra i rami: la selva piove frecce su chi osa entrarvi.",
	"for_panther": "Pelle di pantera, artigli di ferro e un balzo che nessuno vede: i migliori della giungla.",
	"for_buffalo": "Montano grandi bufali dalle corna a mezzaluna: lenti, massicci, travolgenti.",
	"templeguard": "I custodi delle piramidi di Ixcala: maschere di giada, mazze di ossidiana e fede incrollabile.",
	"poisonmasters": "Gli speziali-guerrieri di Vantara: ogni dardo sa di morte lenta e nessuna armatura li ferma.",
	"iso_levy": "Gente di barca con un arpione e una vela per mantello: il mare li ha fatti duri.",
	"iso_marines": "Soldati di nave: scalzi sul ponte, sciabola corta e rotella, sempre all'attacco.",
	"iso_harpoon": "Lanciano arpioni legati a una cima: la preda non scappa, nemmeno se è un uomo.",
	"iso_boarders": "Ganci d'abbordaggio e asce da ponte: saltano sulla riga nemica come su una fiancata.",
	"iso_bowmen": "Tirano dalle sartie e dalle murate: abituati al rullio, centrano anche col mare grosso.",
	"iso_corsairs": "Il fiore degli arrembaggi: sciabola, pistola e un fazzoletto rosso che non sbiadisce mai.",
	"iso_guns": "Archibugi lunghi sulle murate: una salva dalla scogliera e le corazze sono carta.",
	"admiralguard": "I fedelissimi di Morgante: corazza di scaglie, cappello piumato e due lame a testa.",
	"pearldivers": "Tuffatori di Madrepora: coltelli d'osso e lance da pesca, escono dall'acqua e non si fermano.",
	"hoplites": "Falange di bronzo dei Faraglioni: scudo rotondo, lancia lunga e cresta rossa. Il muro dell'antichità.",
}

static func unit(t: String) -> Dictionary:
	if t == "captain":
		return CAPTAIN
	if ENGINE_UNITS.has(t):
		return ENGINE_UNITS[t]
	return UNITS.get(t, UNITS["militia"])

## the company flies the colour its captain chose
static var player_color := Color(0.16, 0.30, 0.80)

static func faction_color(f: String) -> Color:
	if f == "player":
		return player_color
	return FACTIONS.get(f, FACTIONS["bandits"])["color"]

## Army strength estimate (for AI and the balance bar), calibrated on the battle engine
static func power(t: String, men: int) -> float:
	var u: Dictionary = unit(t)
	var melee := float(u["hp"]) * 0.6 + float(u["atk"]) + float(u["def"]) + float(u["dmg"]) * (1.0 + float(u.get("ap", 0.0)) * 0.5) + float(u["armor"]) * 1.2
	var shot := 0.0
	if u.has("rng") and u["kind"] != "engine":
		shot = (float(u["mdmg"]) + float(u.get("pierce", 0)) * 0.5) * clampf(float(u["rng"]) / 110.0, 0.5, 1.5) * clampf(50.0 / float(u["reload"]), 0.6, 1.5) * 0.9
	return men * (melee + shot) * (1.5 if u["kind"] == "cav" else 1.0)

static func army_power(regs: Array) -> float:
	var p := 0.0
	for r in regs:
		p += power(r["type"], int(r["men"]))
	return p
