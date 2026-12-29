extends Resource
class_name NamePool

## Static pools used by WrestlerGenerator (and a few other spots that mint a new wrestler) to
## build random names. Feel free to add/replace entries with your own wrestling-style names.
##
## DEMOGRAPHIC NAME BANKS (phase 26): names aren't drawn from one flat list any more. There are
## four BANKS - "anglo" (American/Canadian/British/Irish/Australian/Scottish/Welsh), "latino"
## (Mexican), "japanese" (Japanese) and "german" (German) - each with its own first/last names, so
## a Japanese wrestler is actually called something Japanese instead of "Marcus Steele". A new
## wrestler's NATIONALITY comes FROM the bank its name was drawn from (get_random_identity), not
## picked separately, so the two always agree. The banks aren't equally likely: NAME_POOL_WEIGHTS
## (50/20/20/10) is a rough shorthand for "most of the world's wrestlers on a roster like this are
## from the Anglo bank's countries, with sizeable Mexican and Japanese scenes and a smaller German
## one" - not a claim about the real world, just what keeps a generated roster feeling varied
## without every fourth name being freakishly foreign. get_random_full_name (used when a name text
## alone is needed - a re-rolled collision, a rival's prospect) still picks a random bank each
## time; get_full_name_with_surname (a relative sharing a surname) matches the FIRST name's bank to
## whichever bank that surname belongs to, so a family's names stay culturally consistent.
##
## EXTERNAL POOLS (phase 83): the lists below are only the BUILT-IN FALLBACK now. ensure_loaded() (called by every getter) fills them from
## res://data/pools/ - or the active mod's copies - through DataPools: the four names_*.json banks, nicknames.json (grouped by gimmick
## flavor, plus the ring-name words) and moves.json (finishers and signatures by move type). A file that is missing or broken leaves
## the built-in list in place for just that part.

static var first_names: Array[String] = [
	"Jack", "Marcus", "Dante", "Viktor", "Diesel", "Rex", "Axel", "Bronson",
	"Cole", "Damian", "Kane", "Leo", "Malik", "Ronan", "Silas", "Tank",
	"Wade", "Zane", "Bruno", "Chase", "Duke", "Gunnar", "Hawk", "Judge",
	"King", "Maddox", "Orion", "Phoenix", "Reign", "Titan",
	"Ash", "Blaze", "Colt", "Dax", "Eli", "Finn", "Grant", "Hugo", "Ivan", "Jett",
	"Kai", "Lars", "Mason", "Nico", "Otto", "Pax", "Quincy", "Rocco", "Sven", "Troy",
	"Uri", "Vince", "Wyatt", "Xander", "Yuri", "Zeke", "Boone", "Cyrus", "Dario", "Emmett"
]

## First names for the women's division (see Divisions).
static var female_first_names: Array[String] = [
	"Jade", "Raven", "Sasha", "Vera", "Mika", "Luna", "Roxy", "Stella",
	"Talia", "Nova", "Blair", "Cleo", "Dana", "Elena", "Freya", "Gemma",
	"Harper", "Ingrid", "Jolene", "Kira", "Lena", "Mara", "Nadia", "Olive",
	"Piper", "Quinn", "Rhea", "Sienna", "Tess", "Uma", "Vivian", "Willow",
	"Xena", "Yara", "Zara", "Alexa", "Bianca", "Carmen", "Delia", "Esme",
	"Fiona", "Greta", "Hana", "Iris", "Josie", "Kali", "Lyra", "Maren",
	"Nell", "Odette", "Petra", "Rosa", "Selene", "Thea", "Ursula", "Val",
	"Wren", "Yvette", "Ada", "Brynn"
]

static var last_names: Array[String] = [
	"Steele", "Slater", "Kingston", "Blackwood", "Savage", "Stone", "Reyes",
	"Vance", "Crane", "Diamond", "Frost", "Grimm", "Hayes", "Knox", "Lynch",
	"Monroe", "North", "Ortega", "Pierce", "Quinn", "Rhodes", "Sharpe",
	"Tate", "Vaughn", "Wolfe", "Cross", "Drake", "Flynn", "Gunn", "Holt",
	"Archer", "Barrett", "Calloway", "Dalton", "Everett", "Fox", "Garrett", "Hale", "Irons", "Jarvis",
	"Keane", "Locke", "Mercer", "Nash", "Osborne", "Prescott", "Quade", "Ryder", "Sullivan", "Thorne",
	"Underwood", "Vega", "Ward", "York", "Zimmer", "Bishop", "Colter", "Dunn", "Ellis", "Ford"
]

## The "latino" demographic bank (see the class doc comment) - Mexican wrestlers.
static var latino_first_names: Array[String] = [
	"Mateo", "Santiago", "Diego", "Rafael", "Emilio", "Joaquin", "Alejandro", "Esteban",
	"Fernando", "Ricardo", "Salvador", "Gael", "Andres", "Rodrigo", "Tomas", "Sergio",
	"Mauricio", "Emiliano", "Pablo", "Nestor", "Cesar", "Marco", "Vicente", "Ramon",
	"Julio", "Arturo", "Renato", "Ignacio", "Leonel", "Octavio"
]
static var latino_female_first_names: Array[String] = [
	"Sofia", "Valentina", "Camila", "Isabella", "Lucia", "Ximena", "Renata", "Daniela",
	"Paulina", "Alejandra", "Carolina", "Fernanda", "Gabriela", "Mariana", "Adriana", "Rosario",
	"Guadalupe", "Dulce", "Yolanda", "Marisol", "Perla", "Esperanza", "Consuelo", "Beatriz",
	"Antonia", "Catalina", "Soledad", "Isadora", "Milagros", "Ines"
]
static var latino_last_names: Array[String] = [
	"Garcia", "Hernandez", "Martinez", "Lopez", "Gonzalez", "Rodriguez", "Perez", "Sanchez",
	"Ramirez", "Torres", "Flores", "Rivera", "Gomez", "Diaz", "Cruz", "Morales",
	"Ortiz", "Gutierrez", "Chavez", "Ramos", "Jimenez", "Vargas", "Castillo", "Salazar",
	"Mendoza", "Guerrero", "Medina", "Aguilar", "Delgado", "Nunez"
]

## The "japanese" demographic bank - Japanese wrestlers, romanized "First Last" like everyone else.
static var japanese_first_names: Array[String] = [
	"Kenji", "Hiroshi", "Takashi", "Daisuke", "Ryota", "Kazuki", "Shingo", "Yuto",
	"Haruto", "Sota", "Kenta", "Ren", "Ryo", "Shun", "Taiga", "Kaito",
	"Riku", "Akira", "Naoki", "Yusuke", "Tatsuya", "Masato", "Kosuke", "Hayato",
	"Ryosuke", "Shohei", "Tomoya", "Yuki", "Daichi", "Kohei"
]
static var japanese_female_first_names: Array[String] = [
	"Aiko", "Haruka", "Yui", "Sakura", "Nanami", "Rina", "Emi", "Miku",
	"Airi", "Hina", "Yuna", "Kokoro", "Mio", "Saki", "Ayaka", "Chika",
	"Nozomi", "Riko", "Sora", "Yumi", "Kanako", "Megumi", "Natsuki", "Reina",
	"Asuka", "Mai", "Kotone", "Ami", "Izumi", "Yoshiko"
]
static var japanese_last_names: Array[String] = [
	"Sato", "Suzuki", "Takahashi", "Tanaka", "Watanabe", "Ito", "Yamamoto", "Nakamura",
	"Kobayashi", "Kato", "Yoshida", "Yamada", "Sasaki", "Yamaguchi", "Matsumoto", "Inoue",
	"Kimura", "Shimizu", "Hayashi", "Saito", "Ishikawa", "Ogawa", "Fujita", "Okada",
	"Goto", "Nakagawa", "Harada", "Mori", "Endo", "Aoki"
]

## The "german" demographic bank - German wrestlers.
static var german_first_names: Array[String] = [
	"Lukas", "Maximilian", "Sebastian", "Felix", "Jonas", "Niklas", "Tobias", "Matthias",
	"Florian", "Stefan", "Andreas", "Christian", "Dominik", "Fabian", "Markus", "Wolfgang",
	"Klaus", "Heinrich", "Dieter", "Gunther", "Rudiger", "Bastian", "Leon", "Julian",
	"Moritz", "Konrad", "Emil", "Wilhelm", "Friedrich", "Armin"
]
static var german_female_first_names: Array[String] = [
	"Anna", "Lena", "Sophie", "Marie", "Laura", "Julia", "Hannah", "Lea",
	"Emma", "Nele", "Frieda", "Charlotte", "Klara", "Johanna", "Katharina", "Sabine",
	"Ute", "Gisela", "Helga", "Ilse", "Brigitte", "Christel", "Elke", "Monika",
	"Andrea", "Birgit", "Carola", "Dorothea", "Vroni", "Renate"
]
static var german_last_names: Array[String] = [
	"Muller", "Schmidt", "Schneider", "Fischer", "Weber", "Meyer", "Wagner", "Becker",
	"Schulz", "Hoffmann", "Koch", "Bauer", "Richter", "Klein", "Wolf", "Schroeder",
	"Neumann", "Schwarz", "Zimmermann", "Braun", "Kruger", "Hofmann", "Hartmann", "Lange",
	"Werner", "Krause", "Lehmann", "Schmid", "Huber", "Kaiser"
]

## Stored without quotation marks - screens add quotes when they display one
## (e.g. "Iron" on a profile page).
static var nicknames: Array[String] = [
	"The Destroyer", "Iron", "The Machine", "Showtime", "The Wildcard",
	"Relentless", "The Phenom", "Lightning", "The Predator", "Savage",
	"The Outlaw", "Untouchable", "The Beast", "Golden", "The Enforcer",
	""  # some wrestlers just don't have one
]

static var nationalities: Array[String] = [
	"American", "Canadian", "British", "Irish", "Australian", "Mexican",
	"Japanese", "German", "Scottish", "Welsh"
]

## Simple flavor gimmicks - not tied to any real performer, purely generic
## descriptors for now. A dedicated gimmick-editing screen can replace
## this later.
static var gimmicks: Array[String] = [
	"None", "Cocky Veteran", "Underdog", "Silent Enforcer",
	"Charismatic Showman", "Monster Heel", "Technical Purist",
	"Hardcore Icon", "Masked Mystery", "Corporate Suit", "Rebel Outsider"
]

static var finisher_moves: Array[String] = [
	"The Reckoning", "Falcon's Descent", "Steel Driver", "Crown Breaker",
	"Midnight Special", "The Verdict", "Hail Mary", "Blackout",
	"Final Curtain", "The Equalizer", "Gravity Well", "Last Rites"
]

static var signature_moves: Array[String] = [
	"Spinning Backfist", "Suicide Dive", "Sleeper Hold", "Powerslam",
	"Discus Clothesline", "Springboard Moonsault", "German Suplex",
	"Superkick", "Diving Elbow Drop", "Figure Four", "Chokeslam",
	"Spear", "Enziguri", "Brainbuster", "Tornado DDT"
]


# --- Loading the external pools (phase 83) ---------------------------------------------------------

## The chance a new wrestler has no nickname at all.
const NO_NICKNAME_CHANCE: float = 0.15

## The built-in lists above, kept the first time the pools load so a later reload (another mod, or none) can fall back to them.
static var _defaults: Dictionary = {}
## DataPools.generation the lists were last loaded for (0 = never).
static var _loaded_generation: int = 0
## Nicknames by gimmick flavor (nicknames.json "flavors"); empty = draw from `nicknames`.
static var _nickname_flavors: Dictionary = {}
## Move names by type (moves.json): finishers and signatures. Empty = the flat lists above with a random type.
static var _finisher_pool: Dictionary = {}
static var _signature_pool: Dictionary = {}
## The ring-name words by flavor (nicknames.json "ring_name_words"; FLAVOR_WORDS if it has none).
static var _ring_words: Dictionary = {}


## Loads the pools if they haven't been, or the active mod has changed since (see DataPools).
static func ensure_loaded() -> void:
	if _loaded_generation != DataPools.generation:
		reload()


## (Re)reads every pool file, falling back to the built-in lists part by part.
static func reload() -> void:
	if _defaults.is_empty():
		_defaults = {
			"first_names": first_names.duplicate(), "female_first_names": female_first_names.duplicate(), "last_names": last_names.duplicate(),
			"latino_first_names": latino_first_names.duplicate(), "latino_female_first_names": latino_female_first_names.duplicate(),
			"latino_last_names": latino_last_names.duplicate(), "japanese_first_names": japanese_first_names.duplicate(),
			"japanese_female_first_names": japanese_female_first_names.duplicate(), "japanese_last_names": japanese_last_names.duplicate(),
			"german_first_names": german_first_names.duplicate(), "german_female_first_names": german_female_first_names.duplicate(),
			"german_last_names": german_last_names.duplicate(), "nicknames": nicknames.duplicate(),
			"finisher_moves": finisher_moves.duplicate(), "signature_moves": signature_moves.duplicate(),
		}
	_loaded_generation = DataPools.generation
	first_names = _list("names_anglo.json", "first_names", "first_names")
	female_first_names = _list("names_anglo.json", "female_first_names", "female_first_names")
	last_names = _list("names_anglo.json", "last_names", "last_names")
	latino_first_names = _list("names_latino.json", "first_names", "latino_first_names")
	latino_female_first_names = _list("names_latino.json", "female_first_names", "latino_female_first_names")
	latino_last_names = _list("names_latino.json", "last_names", "latino_last_names")
	japanese_first_names = _list("names_japanese.json", "first_names", "japanese_first_names")
	japanese_female_first_names = _list("names_japanese.json", "female_first_names", "japanese_female_first_names")
	japanese_last_names = _list("names_japanese.json", "last_names", "japanese_last_names")
	german_first_names = _list("names_german.json", "first_names", "german_first_names")
	german_female_first_names = _list("names_german.json", "female_first_names", "german_female_first_names")
	german_last_names = _list("names_german.json", "last_names", "german_last_names")

	# Nicknames by flavor; the flat list is every one of them.
	_nickname_flavors = {}
	var all_nicknames: Array[String] = []
	var flavors: Dictionary = DataPools.get_section("nicknames.json", "flavors")
	for flavor in flavors:
		var names: Array[String] = DataPools.to_string_list(flavors[flavor])
		if names.is_empty():
			continue
		_nickname_flavors[String(flavor)] = names
		for nickname in names:
			if not all_nicknames.has(nickname):
				all_nicknames.append(nickname)
	nicknames = all_nicknames if not all_nicknames.is_empty() else (_defaults["nicknames"] as Array[String]).duplicate()

	# Ring-name words: only flavors with both adjectives and nouns count.
	_ring_words = {}
	var words: Dictionary = DataPools.get_section("nicknames.json", "ring_name_words")
	for flavor in words:
		if words[flavor] is Dictionary:
			var adjectives: Array[String] = DataPools.to_string_list(words[flavor].get("adjectives", []))
			var nouns: Array[String] = DataPools.to_string_list(words[flavor].get("nouns", []))
			if not adjectives.is_empty() and not nouns.is_empty():
				_ring_words[String(flavor)] = {"adjectives": adjectives, "nouns": nouns}
	if not _ring_words.has("plain"):
		_ring_words["plain"] = FLAVOR_WORDS["plain"]

	# Moves.
	var moves: Dictionary = DataPools.get_move_pools()
	_finisher_pool = moves["finishers"]
	_signature_pool = moves["signatures"]
	finisher_moves = _flatten(_finisher_pool, "finisher_moves")
	signature_moves = _flatten(_signature_pool, "signature_moves")


static func _list(file_name: String, key: String, default_key: String) -> Array[String]:
	var loaded: Array[String] = DataPools.get_string_list(file_name, key)
	return loaded if not loaded.is_empty() else (_defaults[default_key] as Array[String]).duplicate()


static func _flatten(pool: Dictionary, default_key: String) -> Array[String]:
	var names: Array[String] = []
	for move_type in pool:
		for move_name in pool[move_type]:
			if not names.has(move_name):
				names.append(move_name)
	return names if not names.is_empty() else (_defaults[default_key] as Array[String]).duplicate()


## How many names each pool holds right now (for checks and the mod manager): {"anglo": {"first", "female", "last"}, ..., "nicknames",
## "finishers", "signatures", "flavors"}.
static func get_pool_sizes() -> Dictionary:
	ensure_loaded()
	var sizes: Dictionary = {}
	for pool in NAME_POOL_WEIGHTS:
		sizes[pool] = {"first": _first_names_for_pool(pool, "Male").size(), "female": _first_names_for_pool(pool, "Female").size(), "last": _last_names_for_pool(pool).size()}
	sizes["nicknames"] = nicknames.size()
	sizes["flavors"] = _nickname_flavors.keys()
	sizes["finishers"] = finisher_moves.size()
	sizes["signatures"] = signature_moves.size()
	return sizes


# --- Demographic banks -----------------------------------------------------------------------

## How often each bank is drawn from (see the class doc comment). Keys are the bank names used
## throughout this file; values don't need to add to 100, they're just relative weight.
const NAME_POOL_WEIGHTS: Dictionary = {"anglo": 50.0, "latino": 20.0, "japanese": 20.0, "german": 10.0}

## Which NamePool.nationalities value(s) each bank can produce.
const POOL_NATIONALITIES: Dictionary = {
	"anglo": ["American", "Canadian", "British", "Irish", "Australian", "Scottish", "Welsh"],
	"latino": ["Mexican"],
	"japanese": ["Japanese"],
	"german": ["German"],
}


## Picks a bank, weighted by NAME_POOL_WEIGHTS.
static func get_random_pool() -> String:
	var total: float = 0.0
	for key in NAME_POOL_WEIGHTS:
		total += float(NAME_POOL_WEIGHTS[key])
	var roll: float = randf() * total
	var acc: float = 0.0
	for key in NAME_POOL_WEIGHTS:
		acc += float(NAME_POOL_WEIGHTS[key])
		if roll <= acc:
			return String(key)
	return "anglo"


## A nationality this bank can produce (one is picked if the bank covers several, e.g. "anglo").
static func get_nationality_for_pool(pool: String) -> String:
	var options: Array = POOL_NATIONALITIES.get(pool, POOL_NATIONALITIES["anglo"])
	return String(options[randi() % options.size()])


## (Phase 99) EXTRA BANKS for the world talent market (TalentMarket): names for the territories the four classic banks don't cover. They
## are never drawn by the weighted random pick (NAME_POOL_WEIGHTS is unchanged, so generated rosters look as before) - only for a
## wrestler of one of their nationalities (NATIONALITY_BANKS). Built in, not in the JSON pools (a mod can't replace them yet).
const EXTRA_BANKS: Dictionary = {
	"arabic": {
		"male": ["Ahmed", "Omar", "Youssef", "Karim", "Tarek", "Khaled", "Hassan", "Mahmoud", "Samir", "Nabil", "Rami", "Walid", "Faris", "Ziad",
			"Hamza", "Bilal", "Amir", "Sami", "Adel", "Majid", "Nasser", "Yasin", "Idris", "Malik", "Rachid"],
		"female": ["Layla", "Nour", "Yasmin", "Salma", "Amira", "Rania", "Dina", "Hana", "Mariam", "Leila", "Samira", "Zainab", "Farah", "Lina",
			"Aisha", "Huda", "Rasha", "Soraya"],
		"last": ["Haddad", "Mansour", "El-Sayed", "Khalil", "Nasser", "Hamdi", "Saleh", "Farouk", "Benali", "Amrani", "Idrissi", "El-Masri",
			"Qasim", "Rahman", "Aziz", "Darwish", "Fahmy", "Tazi", "Bennani", "Al-Harbi", "Al-Otaibi", "Zaki", "Shaker", "Kamal"],
	},
	"korean": {
		"male": ["Min-jun", "Seo-jun", "Ji-ho", "Hyun-woo", "Dong-hyun", "Jae-won", "Sung-min", "Tae-yang", "Woo-jin", "Joon-ho", "Kyung-soo",
			"Sang-hoon", "Yong-ho", "Jin-woo", "Chan-yeol", "Do-yoon"],
		"female": ["Ji-woo", "Seo-yeon", "Min-ji", "Ha-eun", "Soo-ah", "Yu-na", "Eun-bi", "Hye-jin", "Da-eun", "Ji-yeon", "So-yeon", "Ye-jin"],
		"last": ["Kim", "Lee", "Park", "Choi", "Jung", "Kang", "Cho", "Yoon", "Jang", "Lim", "Han", "Oh", "Seo", "Shin", "Kwon", "Hwang", "Ahn",
			"Song", "Yoo", "Hong"],
	},
	"chinese": {
		"male": ["Wei", "Jun", "Hao", "Lei", "Bo", "Ming", "Tao", "Jian", "Feng", "Long", "Kai", "Yong", "Zhen", "Xiang", "Peng", "Rui", "Gang"],
		"female": ["Mei", "Lin", "Xiu", "Ying", "Hui", "Fang", "Jing", "Yan", "Na", "Qing", "Xia", "Lan", "Yue"],
		"last": ["Wang", "Li", "Zhang", "Liu", "Chen", "Yang", "Huang", "Zhao", "Wu", "Zhou", "Xu", "Sun", "Ma", "Zhu", "Hu", "Guo", "He", "Lin",
			"Gao", "Luo"],
	},
	"indian": {
		"male": ["Arjun", "Rohan", "Vikram", "Aditya", "Rahul", "Karan", "Siddharth", "Amit", "Raj", "Dev", "Kabir", "Nikhil", "Sanjay", "Ravi",
			"Anil", "Vijay", "Harish", "Ishaan", "Pranav", "Manoj"],
		"female": ["Priya", "Ananya", "Kavya", "Neha", "Pooja", "Riya", "Sneha", "Divya", "Meera", "Isha", "Anjali", "Lakshmi", "Shreya", "Nisha"],
		"last": ["Sharma", "Singh", "Patel", "Kumar", "Gupta", "Reddy", "Rao", "Nair", "Iyer", "Mehta", "Joshi", "Chopra", "Verma", "Malhotra",
			"Kapoor", "Bhatia", "Das", "Pillai", "Menon", "Khanna"],
	},
	"african": {
		"male": ["Chinedu", "Emeka", "Tunde", "Kwame", "Kofi", "Obinna", "Femi", "Segun", "Ikenna", "Yaw", "Kwesi", "Babajide", "Olu", "Chukwuma",
			"Nnamdi", "Adebayo", "Kojo", "Ifeanyi"],
		"female": ["Ngozi", "Amaka", "Funmi", "Adaeze", "Chioma", "Abena", "Akosua", "Efua", "Yetunde", "Folake", "Nneka", "Ama", "Ifeoma", "Bisi"],
		"last": ["Okafor", "Adeyemi", "Okonkwo", "Mensah", "Boateng", "Eze", "Nwosu", "Balogun", "Owusu", "Asante", "Obi", "Afolabi", "Ogunleye",
			"Nwachukwu", "Darko", "Appiah", "Okoro", "Bello", "Agyeman"],
	},
	"slavic": {
		"male": ["Piotr", "Tomasz", "Marek", "Krzysztof", "Pawel", "Andrzej", "Dmitri", "Ivan", "Sergei", "Alexei", "Nikolai", "Mikhail",
			"Viktor", "Oleg", "Artem", "Kamil", "Jakub", "Bartosz"],
		"female": ["Anna", "Katarzyna", "Magdalena", "Agnieszka", "Natalia", "Olga", "Irina", "Svetlana", "Tatiana", "Ekaterina", "Zofia",
			"Marta", "Daria", "Alina"],
		"last": ["Kowalski", "Nowak", "Wisniewski", "Wojcik", "Kaminski", "Lewandowski", "Zielinski", "Szymanski", "Ivanov", "Petrov",
			"Volkov", "Sokolov", "Smirnov", "Kuznetsov", "Popov", "Morozov", "Novikov", "Fedorov", "Orlov", "Pavlov"],
	},
	"romance": {
		"male": ["Luc", "Julien", "Antoine", "Mathieu", "Pierre", "Nicolas", "Hugo", "Thomas", "Marco", "Luca", "Alessandro", "Giovanni",
			"Matteo", "Lorenzo", "Davide", "Andrea", "Stefano", "Fabio"],
		"female": ["Camille", "Chloe", "Manon", "Sophie", "Elodie", "Margaux", "Giulia", "Chiara", "Francesca", "Valentina", "Sara", "Elena",
			"Alessia", "Martina"],
		"last": ["Martin", "Bernard", "Dubois", "Laurent", "Moreau", "Lefebvre", "Girard", "Fontaine", "Rossi", "Russo", "Ferrari", "Esposito",
			"Bianchi", "Romano", "Colombo", "Ricci", "Marino", "Greco", "Bruno", "Gallo"],
	},
}
## (Phase 99) The bank for each nationality outside POOL_NATIONALITIES (checked first by get_pool_for_nationality).
const NATIONALITY_BANKS: Dictionary = {
	"Egyptian": "arabic", "Moroccan": "arabic", "Saudi": "arabic", "Korean": "korean", "Chinese": "chinese", "Indian": "indian",
	"Nigerian": "african", "Ghanaian": "african", "Polish": "slavic", "Russian": "slavic", "French": "romance", "Italian": "romance",
	"Spanish": "latino", "Argentine": "latino", "Brazilian": "latino", "Puerto Rican": "latino", "Filipino": "latino",
	"Dutch": "german", "Swedish": "german", "New Zealander": "anglo", "South African": "anglo", "Jamaican": "anglo",
}
static var _extra_cache: Dictionary = {}


## Which bank a NATIONALITY belongs to (the reverse of get_nationality_for_pool). (Phase 99) NATIONALITY_BANKS first.
static func get_pool_for_nationality(nationality: String) -> String:
	if NATIONALITY_BANKS.has(nationality):
		return String(NATIONALITY_BANKS[nationality])
	for key in POOL_NATIONALITIES:
		if (POOL_NATIONALITIES[key] as Array).has(nationality):
			return String(key)
	return "anglo"


## (Phase 99) A full name that fits `nationality` (from its bank - an extra bank where it has one).
static func get_name_for_nationality(nationality: String, gender: String = "Male") -> String:
	var pool: String = get_pool_for_nationality(nationality)
	var f: Array[String] = _first_names_for_pool(pool, gender)
	var l: Array[String] = _last_names_for_pool(pool)
	return "%s %s" % [f[randi() % f.size()], l[randi() % l.size()]]


## Which bank a SURNAME belongs to, by checking each bank's own last-name list. "anglo" if it
## isn't recognized (an invented or player-typed surname, most likely).
static func get_pool_for_surname(surname: String) -> String:
	for key in ["latino", "japanese", "german"]:
		if _last_names_for_pool(key).has(surname):
			return key
	for key in EXTRA_BANKS:
		if (EXTRA_BANKS[key]["last"] as Array).has(surname):
			return String(key)
	return "anglo"


## (Phase 99) An extra bank's list as a typed array, built once.
static func _extra_list(pool: String, part: String) -> Array[String]:
	var key: String = pool + ":" + part
	if not _extra_cache.has(key):
		var list: Array[String] = []
		list.assign(EXTRA_BANKS[pool][part])
		_extra_cache[key] = list
	return _extra_cache[key]


static func _first_names_for_pool(pool: String, gender: String) -> Array[String]:
	ensure_loaded()
	if EXTRA_BANKS.has(pool):
		return _extra_list(pool, "female" if gender == "Female" else "male")
	match pool:
		"latino": return latino_female_first_names if gender == "Female" else latino_first_names
		"japanese": return japanese_female_first_names if gender == "Female" else japanese_first_names
		"german": return german_female_first_names if gender == "Female" else german_first_names
		_: return female_first_names if gender == "Female" else first_names


static func _last_names_for_pool(pool: String) -> Array[String]:
	ensure_loaded()
	if EXTRA_BANKS.has(pool):
		return _extra_list(pool, "last")
	match pool:
		"latino": return latino_last_names
		"japanese": return japanese_last_names
		"german": return german_last_names
		_: return last_names


# --- Names -------------------------------------------------------------------------------------

static func get_random_first_name(gender: String = "Male") -> String:
	var pool: Array[String] = _first_names_for_pool("anglo", gender)
	return pool[randi() % pool.size()]


## A random name from a random bank (the bank isn't reported - use get_random_identity if the
## nationality it implies matters too, so the two always agree).
static func get_random_full_name(gender: String = "Male") -> String:
	var pool: String = get_random_pool()
	var f: Array[String] = _first_names_for_pool(pool, gender)
	var l: Array[String] = _last_names_for_pool(pool)
	return "%s %s" % [f[randi() % f.size()], l[randi() % l.size()]]


## A name AND the nationality it belongs to, drawn from the same bank so they always agree - what
## WrestlerGenerator uses to give a brand-new wrestler their identity.
static func get_random_identity(gender: String = "Male") -> Dictionary:
	return get_random_identity_from(get_random_pool(), gender)


## The same as get_random_identity, but from a CHOSEN bank rather than a weighted random one -
## what a scout assigned to a territory uses to bias who turns up (see Scouting, FreeAgency).
static func get_random_identity_from(pool: String, gender: String = "Male") -> Dictionary:
	var f: Array[String] = _first_names_for_pool(pool, gender)
	var l: Array[String] = _last_names_for_pool(pool)
	return {"name": "%s %s" % [f[randi() % f.size()], l[randi() % l.size()]], "nationality": get_nationality_for_pool(pool)}


## A random first name with a chosen surname (for relatives) - the first name comes from
## whichever bank that surname belongs to, so a family's names stay culturally consistent.
static func get_full_name_with_surname(surname: String, gender: String = "Male") -> String:
	var pool: String = get_pool_for_surname(surname)
	var f: Array[String] = _first_names_for_pool(pool, gender)
	return "%s %s" % [f[randi() % f.size()], surname]


## The nationality that fits a surname (see get_full_name_with_surname) - used to keep a
## relative's nationality matching the family name they were just given.
static func get_nationality_for_surname(surname: String) -> String:
	return get_nationality_for_pool(get_pool_for_surname(surname))


## The surname of a "First Last" name.
static func get_surname(full_name: String) -> String:
	var parts: PackedStringArray = full_name.split(" ")
	return parts[parts.size() - 1]


## A nickname - from the gimmick `flavor`'s own list (nicknames.json) when there is one, else any; sometimes none at all ("").
static func get_random_nickname(flavor: String = "") -> String:
	ensure_loaded()
	if randf() < NO_NICKNAME_CHANCE:
		return ""
	var pool: Array = _nickname_flavors.get(flavor, nicknames) if flavor != "" else nicknames
	if pool.is_empty():
		return ""
	return String(pool[randi() % pool.size()])


## Weighted by NAME_POOL_WEIGHTS, same as a random name's bank - so nationality and the names
## generated alongside it are drawn from a consistent picture of the world (see get_random_identity).
static func get_random_nationality() -> String:
	return get_nationality_for_pool(get_random_pool())


static func get_random_gimmick() -> String:
	return gimmicks[randi() % gimmicks.size()]


static func get_random_finisher() -> String:
	ensure_loaded()
	return finisher_moves[randi() % finisher_moves.size()]


## (Phase 83) A finisher with its type from moves.json (a random type if the pool has none - the built-in names).
static func get_random_finisher_move() -> WrestlingMove:
	ensure_loaded()
	return _typed_move(_finisher_pool, finisher_moves)


## (Phase 83) `count` distinct signature moves with their types from moves.json.
static func get_random_signature_move_list(count: int) -> Array[WrestlingMove]:
	ensure_loaded()
	var result: Array[WrestlingMove] = []
	var used: Array[String] = []
	var attempts: int = 0
	while result.size() < count and attempts < count * 10:
		attempts += 1
		var move: WrestlingMove = _typed_move(_signature_pool, signature_moves)
		if not used.has(move.move_name):
			used.append(move.move_name)
			result.append(move)
	return result


## A move drawn from a type -> names pool (each name equally likely), or from `flat` with a random type when the pool is empty.
static func _typed_move(pool: Dictionary, flat: Array[String]) -> WrestlingMove:
	if pool.is_empty():
		return WrestlingMove.make(flat[randi() % flat.size()], WrestlingMove.MOVE_TYPES[randi() % WrestlingMove.MOVE_TYPES.size()])
	var total: int = 0
	for move_type in pool:
		total += (pool[move_type] as Array).size()
	var roll: int = randi() % total
	for move_type in pool:
		var names: Array = pool[move_type]
		if roll < names.size():
			return WrestlingMove.make(String(names[roll]), String(move_type))
		roll -= names.size()
	return WrestlingMove.make(flat[0], WrestlingMove.MOVE_TYPES[0])


## The type moves.json gives a move name ("" if it isn't in either pool).
static func get_move_type(move_name: String) -> String:
	ensure_loaded()
	for pool in [_finisher_pool, _signature_pool]:
		for move_type in pool:
			if (pool[move_type] as Array).has(move_name):
				return String(move_type)
	return ""


## Returns `count` distinct signature moves (no duplicates within one call).
static func get_random_signature_moves(count: int) -> Array[String]:
	ensure_loaded()
	var pool: Array[String] = signature_moves.duplicate()
	pool.shuffle()
	var result: Array[String] = []
	for i in range(min(count, pool.size())):
		result.append(pool[i])
	return result


# --- Gimmick-aware ring name suggestions (see Personas.suggest_ring_names) ----------------------
##
## Every gimmick is tagged with a FLAVOR (GIMMICK_FLAVORS); each flavor has its own small bank of
## adjectives and nouns (FLAVOR_WORDS). From those, suggest_ring_names builds three styles of
## candidate name: STANDALONE (a stage name with no trace of their real one, e.g. "The Reaper"),
## DRESSED (their own surname dressed up, e.g. "The Savage Steele" or "Steele the Reaper") and
## TAGGED (a quoted nickname bolted onto their real name, e.g. "\"Reaper\" Jack Steele" - the
## classic wrestling moniker). A gimmick not listed here (or "None") falls back to "plain".

const GIMMICK_FLAVORS: Dictionary = {
	"Charismatic Showman": "showman", "Cocky Veteran": "showman", "Underdog": "hero",
	"Silent Enforcer": "menace", "Monster Heel": "menace", "Technical Purist": "technical",
	"Hardcore Icon": "menace", "Masked Mystery": "mystery", "Corporate Suit": "showman",
	"Rebel Outsider": "outlaw", "High-Flying Daredevil": "hero", "Fan Favourite": "hero",
	"Foreign Menace": "menace", "Patriot": "hero", "Comedy Act": "showman",
	"Cult Leader": "mystery", "Street Brawler": "menace", "Ring General": "technical",
	"Living Legend": "hero",
	"Submission Hunter": "technical", "Wrecking Machine": "menace", "Anti-Hero": "outlaw",
	"Trickster": "outlaw", "Veteran Mentor": "hero", "Vicious Sadist": "menace",
	"Weapon Master": "menace", "Prodigy": "hero", "Old-School Grinder": "menace",
	"Glamorous Diva": "showman", "Fired-Up Brawler": "hero", "Chaotic Wildcard": "outlaw",
	"Company Man": "hero", "Aerial Assassin": "menace", "Foreign Aristocrat": "mystery",
	"Rising Powerhouse": "hero", "Cerebral Assassin": "technical",
}

const FLAVOR_WORDS: Dictionary = {
	"plain": {"adjectives": ["Solid", "Steady", "Familiar"], "nouns": ["Wrestler", "Competitor", "Pro"]},
	"menace": {"adjectives": ["Savage", "Merciless", "Brutal", "Ruthless", "Vicious", "Relentless"],
		"nouns": ["Beast", "Destroyer", "Behemoth", "Reaper", "Juggernaut", "Enforcer"]},
	"showman": {"adjectives": ["Dazzling", "Electric", "Golden", "Spectacular", "Sensational"],
		"nouns": ["Showman", "Icon", "Sensation", "Star", "Showstopper"]},
	"technical": {"adjectives": ["Precision", "Surgical", "Methodical", "Calculated"],
		"nouns": ["Technician", "Professor", "Scientist", "Craftsman", "Mastermind"]},
	"outlaw": {"adjectives": ["Renegade", "Reckless", "Wild", "Rogue", "Untamed"],
		"nouns": ["Outlaw", "Rebel", "Maverick", "Renegade", "Wildcard"]},
	"mystery": {"adjectives": ["Masked", "Shadow", "Phantom", "Hidden"],
		"nouns": ["Mystery", "Enigma", "Phantom", "Ghost", "Shade"]},
	"hero": {"adjectives": ["Fearless", "Valiant", "Golden", "True"],
		"nouns": ["Hero", "Champion", "Fighter", "Guardian", "Favourite"]},
}


## (Phase 83: gimmicks.json's "flavor" tag first - so a mod's own gimmicks get one - then GIMMICK_FLAVORS.)
static func get_gimmick_flavor(gimmick_name: String) -> String:
	var tagged: String = Gimmicks.get_flavor(gimmick_name)
	if tagged != "":
		return tagged
	return String(GIMMICK_FLAVORS.get(gimmick_name, "plain"))


## Up to `count` candidate ring names for `real_name` playing `gimmick_name`, mixing all three
## styles. Doesn't check them against the roster - Personas.suggest_ring_names does that.
static func suggest_ring_names(real_name: String, gimmick_name: String, count: int = 6) -> Array[String]:
	ensure_loaded()
	var flavor: String = get_gimmick_flavor(gimmick_name)
	var words: Dictionary = _ring_words.get(flavor, FLAVOR_WORDS.get(flavor, _ring_words["plain"]))
	var adjectives: Array = words["adjectives"]
	var nouns: Array = words["nouns"]
	var parts: PackedStringArray = real_name.split(" ")
	var first: String = parts[0] if parts.size() > 0 else real_name
	var surname: String = parts[parts.size() - 1] if parts.size() > 0 else real_name
	var results: Array[String] = []
	var attempts: int = 0
	while results.size() < count and attempts < count * 8:
		attempts += 1
		var adjective: String = adjectives[randi() % adjectives.size()]
		var noun: String = nouns[randi() % nouns.size()]
		var candidate: String = ""
		match attempts % 3:
			0:  # standalone - no trace of their real name
				var variants: Array[String] = [noun, "The %s" % noun, "%s %s" % [adjective, noun]]
				candidate = variants[randi() % variants.size()]
			1:  # dressed - their own surname, gimmick-flavored
				candidate = ("The %s %s" % [adjective, surname]) if randf() < 0.5 else ("%s the %s" % [surname, noun])
			_:  # tagged - a quoted nickname on their real name
				candidate = "\"%s\" %s %s" % [noun, first, surname]
		if candidate != "" and not results.has(candidate):
			results.append(candidate)
	return results
