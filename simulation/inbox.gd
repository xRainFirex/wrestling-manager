extends RefCounted
class_name Inbox

## The rules for the message centre - pure logic, no UI. Messages live in
## GameState.inbox (plain Dictionaries, saved with the game) and a little
## bookkeeping in GameState.inbox_state. The Inbox screen displays them.
##
## A message: {"id": int, "day": int (total days elapsed), "category": String, "from": String (who it is from),
## "subject": String, "body": String, "read": bool, "link": String}.
## `link` says where "Open" goes: a scene path ("res://ui/screens/...tscn"), or
## "wrestler:Name", "storyline:Name", "faction:Name", "title:Name" or "event:Name".
##
## Other rules post messages when something worth knowing happens (an injury, a
## storyline going cold, a show's results...). A message posted with a `key` is
## only posted ONCE per key, so a situation that lasts doesn't nag you every day.
## The daily / weekly / monthly scans below look for situations that have no
## single moment they happen (low cash, a sliding board...).

## (Phase 76: "Around the World" - news from the rival promotions: title changes and classic matches, see Rivals.)
const CATEGORIES: Array[String] = ["Board", "Shows", "Roster", "Medical", "Storylines", "Staff", "Finance", "Talent", "Academy", "Around the World"]
## (The Inbox screen pages through the messages, see its PAGE_SIZE.) Since 2026-10-11 the inbox keeps at most MESSAGES_KEPT: it kept every
## message before, and a Global promotion gets about 2,200 a year (1.7 MB of save after two years).
## A message's `key` (see post) is remembered for KEY_MEMORY_DAYS from the day it was posted, so a "once per key" message can't come again
## within a year. (Until 2026-10-11 the newest 400 keys were kept whatever their age - a Global promotion went through that many in under a
## month, so a yearly key could repeat within weeks.) MAX_SEEN_KEYS is only a safety cap, far above a year's keys (about 2,000 at Global).
const KEY_MEMORY_DAYS: int = 365
const MAX_SEEN_KEYS: int = 10000
const MESSAGES_KEPT: int = 1500
## A show this many days away (or fewer) with an empty card gets a warning in the Inbox - one per show (daily_update). The delegated
## Booking job books Delegation.BOOK_AHEAD_DAYS ahead, earlier in the same day, so a show the staff book is never warned about.
const EMPTY_CARD_WARN_DAYS: int = 3


## Monthly: forgets keys posted more than KEY_MEMORY_DAYS ago. A key from an older save (stored as `true`, with no day) is dated today, so
## it is kept a year from now. Over MAX_SEEN_KEYS (it shouldn't happen) the oldest go.
static func forget_old_keys() -> void:
	var seen: Dictionary = _state()["seen"]
	var today: int = GameState.get_total_days_elapsed()
	for key in seen.keys():
		if typeof(seen[key]) == TYPE_BOOL:
			seen[key] = today
		elif today - int(seen[key]) > KEY_MEMORY_DAYS:
			seen.erase(key)
	if seen.size() > MAX_SEEN_KEYS:
		var keys: Array = seen.keys()
		keys.sort_custom(func(a, b) -> bool: return int(seen[a]) < int(seen[b]))
		for key in keys.slice(0, seen.size() - MAX_SEEN_KEYS):
			seen.erase(key)


## Monthly: over MESSAGES_KEPT, the oldest READ messages go first; unread ones only if the read ones aren't enough (oldest first too).
static func trim_old_messages() -> void:
	var excess: int = GameState.inbox.size() - MESSAGES_KEPT
	if excess <= 0:
		return
	var drop: Dictionary = {}
	for pass_read in [true, false]:
		for message in GameState.inbox:
			if drop.size() >= excess:
				break
			if bool(message.get("read", false)) == pass_read and not drop.has(int(message["id"])):
				drop[int(message["id"])] = true
	# (assign: GameState.inbox is a typed Array[Dictionary], and filter returns a plain Array.)
	GameState.inbox.assign(GameState.inbox.filter(func(message: Dictionary) -> bool: return not drop.has(int(message["id"]))))
	GameState.inbox_changed.emit()

## Who a message is "From" unless the poster says otherwise. A sender that is also a staff role ("Head Trainer") is filled in with the name of
## the person you have in that job, e.g. "Head Trainer - Ivan Stone".
const SENDERS: Dictionary = {
	"Board": "The Board", "Shows": "Production Office", "Roster": "Locker Room Liaison", "Medical": "Medical Department",
	"Storylines": "Creative Team", "Staff": "Human Resources", "Finance": "Accounts Department", "Talent": "Talent Relations",
	"Academy": "Head Trainer", "Around the World": "The Wrestling Wire",
}
const SENDER_ROLES: Array[String] = ["Head Trainer", "Talent Relations", "Scout", "Physio", "Road Agent"]
## The kinds of thing find_refs recognises in a message, and their colours.
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var REF_COLORS: Dictionary:
	get: return {
	"Wrestler": UITheme.TEAL, "Alumni": UITheme.TEXT_DIM, "Staff": UITheme.ORANGE, "Title": UITheme.GOLD,
	"Group": UITheme.PURPLE, "Storyline": UITheme.BLUE, "Brand": UITheme.GREEN,
}


static func _state() -> Dictionary:
	var state: Dictionary = GameState.inbox_state
	if not state.has("seen"):
		state["seen"] = {}
	if not state.has("injured"):
		state["injured"] = []
	if not state.has("next_id"):
		state["next_id"] = 1
	return state


## Adds a message (unless `key` was already used). Returns it, or null.
static func post(category: String, subject: String, body: String, link: String = "", key: String = "", sender: String = "") -> Dictionary:
	var state: Dictionary = _state()
	if key != "":
		if state["seen"].has(key):
			return {}
		# The day it was posted: forget_old_keys lets it go after KEY_MEMORY_DAYS.
		state["seen"][key] = GameState.get_total_days_elapsed()

	var message: Dictionary = {
		"id": int(state["next_id"]),
		"day": GameState.get_total_days_elapsed(),
		"category": category,
		"from": _resolve_sender(sender if sender != "" else String(SENDERS.get(category, "The Office"))),
		"subject": subject,
		"body": body,
		"read": false,
		"link": link,
	}
	state["next_id"] = int(state["next_id"]) + 1
	GameState.inbox.append(message)
	GameState.inbox_changed.emit()
	return message


## "Head Trainer" -> "Head Trainer - Ivan Stone" when you have one; other senders are left alone.
static func _resolve_sender(sender: String) -> String:
	if SENDER_ROLES.has(sender) and GameState.staff_state != null:
		var holders: Array[StaffMember] = Staff.get_members(sender)
		if not holders.is_empty():
			return "%s - %s" % [sender, holders[0].staff_name]
	return sender


## Who a message is from (older messages without a sender fall back to their category's).
static func get_sender(message: Dictionary) -> String:
	var sender: String = String(message.get("from", ""))
	return sender if sender != "" else String(SENDERS.get(message.get("category", ""), "The Office"))


# --- Links inside a message ---------------------------------------------------------------------

## Everything a message could link to, by name: your roster, alumni, staff (and job-market candidates), titles, groups and storylines. Each is
## {"name", "kind" (a key of REF_COLORS), "link" (see open_link)}. The first of a name wins (a retired wrestler who now works for you links to their staff profile last).
static func _get_ref_candidates() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen: Dictionary = {}
	var add := func(entry_name: String, kind: String, link: String):
		if entry_name != "" and not seen.has(entry_name):
			seen[entry_name] = true
			found.append({"name": entry_name, "kind": kind, "link": link})
	for w in GameState.roster:
		add.call(w.wrestler_name, "Wrestler", "wrestler:%s" % w.wrestler_name)
		for known_as in Personas.get_all_names(w):
			add.call(known_as, "Wrestler", "wrestler:%s" % w.wrestler_name)
	for member in Staff.get_staff():
		add.call(member.staff_name, "Staff", "staff:%s" % member.staff_name)
	for w in GameState.alumni:
		add.call(w.wrestler_name, "Alumni", "alumni:%s" % w.wrestler_name)
	if GameState.staff_state != null:
		for member in GameState.staff_state.market:
			add.call(member.staff_name, "Staff", "staff:%s" % member.staff_name)
	for title in GameState.titles:
		if title.is_active:
			add.call(title.title_name, "Title", "title:%s" % title.title_name)
	# (Phase 96) Brands link to the Brands screen. A brand and a group can share a name ("Crown" the brand, "Crown" the stable): the name is
	# claimed once (`seen`), by the brand, so the text gets one link, never two over the same words.
	for brand in GameState.brands:
		add.call(brand.brand_name, "Brand", "brand:%s" % brand.brand_name)
	for faction in GameState.factions:
		add.call(faction.faction_name, "Group", "faction:%s" % faction.faction_name)
	for story in GameState.storylines:
		add.call(story.storyline_name, "Storyline", "storyline:%s" % story.storyline_name)
	# Longest names first, so "Ivan Stone Jr." is found before "Ivan Stone".
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]).length() > String(b["name"]).length())
	return found


static func _is_word_char(text: String, index: int) -> bool:
	if index < 0 or index >= text.length():
		return false
	var code: int = text.unicode_at(index)
	return (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code > 191


## Where the names of people, groups and titles appear in `text`: [{"start", "end" (exclusive), "name", "kind", "link"}] in reading order, never overlapping.
## A name only counts as a whole word ("Ivan Stone" is not found inside "Ivan Stoned").
static func find_matches(text: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	if text == "":
		return matches
	var taken: Array[Vector2i] = []
	for candidate in _get_ref_candidates():
		var name_text: String = candidate["name"]
		var from: int = 0
		while true:
			var start: int = text.find(name_text, from)
			if start < 0:
				break
			var end: int = start + name_text.length()
			from = end
			if _is_word_char(text, start - 1) or _is_word_char(text, end):
				continue
			var clash: bool = false
			for span in taken:
				if start < span.y and end > span.x:
					clash = true
					break
			if clash:
				continue
			taken.append(Vector2i(start, end))
			matches.append({"start": start, "end": end, "name": name_text, "kind": candidate["kind"], "link": candidate["link"]})
	matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["start"]) < int(b["start"]))
	return matches


## The distinct things `text` names, in the order they first appear: [{"name", "kind", "link"}].
static func find_refs(text: String) -> Array[Dictionary]:
	var refs: Array[Dictionary] = []
	var seen: Dictionary = {}
	for m in find_matches(text):
		if not seen.has(m["link"]):
			seen[m["link"]] = true
			refs.append({"name": m["name"], "kind": m["kind"], "link": m["link"]})
	return refs


## `text` as BBCode for a RichTextLabel, with every name in `refs` (from find_refs) made a clickable link: [url=N] where N is the ref's index in `refs`.
## Square brackets in the text itself are escaped so they are shown, not read as tags.
static func to_bbcode(text: String, refs: Array[Dictionary]) -> String:
	var index_of: Dictionary = {}
	for i in range(refs.size()):
		index_of[refs[i]["link"]] = i
	var out: String = ""
	var cursor: int = 0
	for m in find_matches(text):
		# (Phase 96) Never two links over the same words (find_matches keeps spans apart; this guards the output all the same).
		if not index_of.has(m["link"]) or int(m["start"]) < cursor:
			continue
		out += _escape(text.substr(cursor, int(m["start"]) - cursor))
		var color: Color = REF_COLORS.get(m["kind"], UITheme.GOLD_LIGHT)
		out += "[url=%d][color=#%s]%s[/color][/url]" % [int(index_of[m["link"]]), color.lightened(0.2).to_html(false), _escape(text.substr(int(m["start"]), int(m["end"]) - int(m["start"])))]
		cursor = int(m["end"])
	out += _escape(text.substr(cursor))
	return out


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func get_unread_count() -> int:
	var count: int = 0
	for message in GameState.inbox:
		if not message["read"]:
			count += 1
	return count


## Newest first, optionally only one category ("" = all).
static func get_messages(category: String = "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i in range(GameState.inbox.size() - 1, -1, -1):
		if category == "" or GameState.inbox[i]["category"] == category:
			found.append(GameState.inbox[i])
	return found


static func mark_read(message: Dictionary) -> void:
	if not message["read"]:
		message["read"] = true
		GameState.inbox_changed.emit()


static func mark_all_read() -> void:
	for message in GameState.inbox:
		message["read"] = true
	GameState.inbox_changed.emit()


static func delete_message(message: Dictionary) -> void:
	GameState.inbox.erase(message)
	GameState.inbox_changed.emit()


static func delete_read() -> void:
	var keep: Array[Dictionary] = []
	for message in GameState.inbox:
		if not message["read"]:
			keep.append(message)
	GameState.inbox = keep
	GameState.inbox_changed.emit()


## "3 days ago" / "today" for a message.
static func get_age_text(message: Dictionary) -> String:
	var days: int = GameState.get_total_days_elapsed() - int(message["day"])
	if days <= 0:
		return "Today"
	if days == 1:
		return "Yesterday"
	return "%d days ago" % days


## Where a message's "Open" button goes. Returns true if it went anywhere.
static func open_link(link: String) -> bool:
	if link == "":
		return false
	if link.begins_with("res://"):
		UIManager.show_section(link)
		return true
	var parts: PackedStringArray = link.split(":", true, 1)
	if parts.size() < 2:
		return false
	var target_name: String = parts[1]
	match parts[0]:
		# (Phase 117) "staff_tab:<tab>" opens the Staff screen on that tab (the Delegation tab's notes).
		"staff_tab":
			UIManager.set_tab("res://ui/screens/staff_screen.tscn", target_name)
			UIManager.show_section("res://ui/screens/staff_screen.tscn")
			return true
		"wrestler":
			var w: Wrestler = GameState.get_wrestler_by_name(target_name)
			if w == null:
				return false
			GameState.selected_wrestler = w
			UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
		"storyline":
			for story in GameState.storylines:
				if story.storyline_name == target_name:
					GameState.selected_storyline = story
					UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
					return true
			return false
		"staff":
			var everyone: Array[StaffMember] = Staff.get_staff().duplicate()
			everyone.append_array(GameState.staff_state.market)
			for member in everyone:
				if member.staff_name == target_name:
					GameState.selected_staff = member
					UIManager.show_screen("res://ui/screens/staff_detail_screen.tscn")
					return true
			return false
		"alumni":
			for retired_wrestler in GameState.alumni:
				if retired_wrestler.wrestler_name == target_name:
					GameState.selected_wrestler = retired_wrestler
					UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
					return true
			return false
		"faction":
			var faction: Faction = Factions.find_by_name(target_name)
			if faction == null:
				return false
			GameState.selected_faction = faction
			UIManager.show_screen("res://ui/screens/faction_detail_screen.tscn")
		"brand":
			# (Phase 96) The Brands screen.
			if Brands.get_brand(target_name) == null:
				return false
			UIManager.show_section("res://ui/screens/brands_screen.tscn")
		"title":
			for title in GameState.titles:
				if title.title_name == target_name:
					GameState.selected_title = title
					UIManager.show_screen("res://ui/screens/title_detail_screen.tscn")
					return true
			return false
		"event":
			for show in GameState.events:
				if show.show_name == target_name:
					GameState.selected_event = show
					UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")
					return true
			return false
		_:
			return false
	return true


# --- Scans -----------------------------------------------------------------------------------

## Every day (from GameState.advance_day): new injuries and recoveries, shows
## today, and wrestlers who have finished resting.
static func daily_update() -> void:
	var state: Dictionary = _state()
	var today: int = GameState.get_total_days_elapsed()

	# Injuries: tell the player when someone gets hurt or comes back.
	var injured_now: Array = []
	for w in GameState.roster:
		if w.is_injured:
			injured_now.append(w.wrestler_name)
			if not state["injured"].has(w.wrestler_name):
				post("Medical", "%s is injured" % w.wrestler_name,
					"%s is out for about %s. You can pay for treatment on the Medical screen." % [w.wrestler_name, UITheme.plural(w.injury_weeks_remaining, "week")],
					"res://ui/screens/medical_screen.tscn")
	for injured_name in state["injured"]:
		if not injured_now.has(injured_name):
			var recovered: Wrestler = GameState.get_wrestler_by_name(injured_name)
			if recovered != null:
				post("Medical", "%s is back" % injured_name, "%s has recovered from injury and is available to be booked." % injured_name, "wrestler:%s" % injured_name)
	state["injured"] = injured_now

	# A show is on today.
	for show in GameState.events:
		if not show.is_completed and not show.is_cancelled and show.scheduled_total_days == today:
			post("Shows", "%s is today" % show.show_name,
				"%s (%s) is scheduled for today with %s and %s booked." % [
					show.show_name, show.show_type, UITheme.plural(show.matches.size(), "match"), UITheme.plural(show.segments.size(), "segment")],
				"event:%s" % show.show_name, "show:%d:%s" % [today, show.show_name])

	# A show coming up soon with nothing on its card, once per show (this runs after Delegation.daily_update, so a card the staff were
	# going to book today is already booked). On the day itself the sim button stops at "Go to Show" anyway.
	for show in Shows.get_unbooked_soon(EMPTY_CARD_WARN_DAYS):
		var days_left: int = show.scheduled_total_days - today
		var booker: StaffMember = Staff.get_show_booker(show)
		post("Shows", "%s has nothing booked" % show.show_name,
			"%s (%s) is %s away and its card is empty. Book it on its event page%s - or cancel it there, which costs confidence." % [
				show.show_name, show.show_type, "a day" if days_left == 1 else "%d days" % days_left,
				", or have %s book it for you with one click" % booker.staff_name if booker != null else ""],
			"event:%s" % show.show_name, "empty_card:%d:%s" % [show.scheduled_total_days, show.show_name])

	# Rest is over.
	for w in Medical.end_finished_rests():
		post("Medical", "%s is rested" % w.wrestler_name, "%s has finished resting and is fit to be booked again." % w.wrestler_name, "wrestler:%s" % w.wrestler_name)


## Every Monday: things that build up over time.
static func weekly_update() -> void:
	var state: Dictionary = _state()
	var week: int = floori(GameState.get_total_days_elapsed() / 7.0)

	# The board's mood.
	if GameState.boardroom != null:
		var board_tier: int = GameState.get_tier_index(GameState.boardroom.confidence["board"])
		if state.has("board_tier") and int(state["board_tier"]) != board_tier:
			var went_up: bool = board_tier > int(state["board_tier"])
			var word: String = GameState.get_confidence_tier(GameState.boardroom.confidence["board"])
			post("Board", "The board is %s" % ("more confident in you" if went_up else "less confident in you"),
				"Board confidence has %s to %s." % ["risen" if went_up else "fallen", word], "res://ui/screens/boardroom_screen.tscn")
		state["board_tier"] = board_tier

	# Staff contracts that are about to run out.
	for member in Staff.get_staff():
		if member.contract_months_remaining <= 3:
			post("Staff", "%s's contract is ending" % member.staff_name,
				"%s (%s) has %s left on their contract. Open their profile to negotiate a new one, or they will leave." % [member.staff_name, member.role, UITheme.plural(member.contract_months_remaining, "month")],
				"staff:%s" % member.staff_name, "staff:%s:%d" % [member.staff_name, member.contract_months_remaining])

	# Ideas from the writers.
	var pitches: Array[Dictionary] = Storylines.get_pitches()
	if not pitches.is_empty():
		post("Storylines", "Your writers have new ideas", "%s to look at on the Storylines screen." % UITheme.plural(pitches.size(), "storyline idea"),
			"res://ui/screens/storylines_screen.tscn", "pitch:%d" % week)

	# Worn-out roster.
	var tired: int = 0
	for w in GameState.roster:
		if not w.is_injured and w.condition < 50:
			tired += 1
	if tired >= 3:
		post("Medical", "The roster is worn out", "%d %s below 50%% condition and at a high injury risk. Consider resting some of them." % [tired, "wrestler is" if tired == 1 else "wrestlers are"],
			"res://ui/screens/medical_screen.tscn", "tired:%d" % week)

	# Wrestlers who feel buried.
	var buried: Array[String] = []
	for w in GameState.roster:
		# (Phase 94) Past their own idle limit (a lower-carder's is longer - LockerRoom.get_idle_limit).
		if LockerRoom.is_idle_too_long(w):
			buried.append(w.wrestler_name)
	if buried.size() >= 2:
		post("Roster", "Wrestlers feel buried", "%s haven't been used in weeks and their morale is suffering." % MatchTypes.join_names(buried.slice(0, 4)) + (" (and %d more)" % (buried.size() - 4) if buried.size() > 4 else ""),
			"res://ui/screens/roster_screen.tscn", "buried:%d" % floori(week / 4.0))

	# Academy graduates.
	for w in GameState.trainees:
		if Development.is_ready(w):
			post("Academy", "%s is ready for the roster" % w.wrestler_name, "%s has developed enough to join the main roster." % w.wrestler_name,
				"res://ui/screens/development_screen.tscn", "ready:%s" % w.wrestler_name)

	# Money.
	if GameState.finances != null:
		var fixed: int = Finances.get_monthly_fixed_costs()
		if GameState.finances.balance < 0:
			post("Finance", "You're in the red", "Cash is %s. Sponsors and the board are nervous." % UITheme.money(GameState.finances.balance),
				"res://ui/screens/finances_screen.tscn", "red:%d" % floori(week / 4.0))
		elif GameState.finances.balance < fixed * 1.5:
			post("Finance", "Cash is getting low", "You have %s - not much more than a month of fixed costs (%s)." % [UITheme.money(GameState.finances.balance), UITheme.money(fixed)],
				"res://ui/screens/finances_screen.tscn", "low:%d" % floori(week / 4.0))


## The 1st of every month: the books for last month, and the board's report.
static func monthly_update() -> void:
	trim_old_messages()
	forget_old_keys()
	var month_key: int = GameState.current_year * 12 + GameState.current_month
	if GameState.finances != null and Finances.has_month_history():
		var net: int = Finances.get_last_month_net()
		post("Finance", "Last month: %s %s" % ["profit of" if net >= 0 else "loss of", UITheme.money(absi(net))],
			"The promotion %s %s last month. Cash is now %s." % ["made" if net >= 0 else "lost", UITheme.money(absi(net)), UITheme.money(GameState.finances.balance)],
			"res://ui/screens/finances_screen.tscn", "month:%d" % month_key)
	if GameState.boardroom != null:
		post("Board", "Monthly board report",
			"The board is %s. Fans: %s. TV: %s. Sponsors: %s." % [
				GameState.get_confidence_tier(GameState.boardroom.confidence["board"]).to_lower(),
				GameState.get_confidence_tier(GameState.boardroom.confidence["fans"]).to_lower(),
				GameState.get_confidence_tier(GameState.boardroom.confidence["tv"]).to_lower() if Boardroom.has_tv_deal() else "no TV deal",
				GameState.get_confidence_tier(GameState.boardroom.confidence["sponsors"]).to_lower()],
			"res://ui/screens/boardroom_screen.tscn", "report:%d" % month_key)
	if not GameState.free_agents.is_empty() or not GameState.prospects.is_empty():
		post("Talent", "New talent on the market",
			"%s and %s are looking for work." % [UITheme.plural(GameState.free_agents.size(), "free agent"), UITheme.plural(GameState.prospects.size(), "academy prospect")],
			"res://ui/screens/free_agency_screen.tscn", "market:%d" % month_key)
