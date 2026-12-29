extends RefCounted
class_name Storylines

## The rules for storylines - pure logic, no UI. The storylines themselves
## live in GameState.storylines (Storyline resources).
##
## Wrestling is a worked performance: YOU decide who wins every match; a storyline
## never decides anything. What it does is make things you book mean more.
##
## The gist:
## - A storyline is a KIND (Feud, Title Chase, Betrayal, Push) that moves through
##   STAGES. Each stage needs a number of "beats": segments (promos, interviews,
##   confrontations, ambushes) booked on a show, or matches between the
##   participants. The last stage is the PAYOFF - a match that ends the storyline.
## - HEAT (0-100) is how much the fans care. Every beat adds heat according to how
##   good it was (star rating); heat fades every week the storyline goes unfed.
## - Hot storylines make the matches between their participants get a hotter
##   crowd, and put more bums on seats (Finances draw bonus). When the storyline
##   ends, how hot it was decides its GRADE (Classic / Success / Mixed / Flop),
##   which lifts (or hurts) the participants and the promotion.
## - Writers pitch ideas, raise the number of storylines you can run, improve
##   segments and slow the heat decay. A Head Booker adds a pitch a week. Interviewers
##   improve promos and interviews.
##
## - (Phase 50) The stipulation a rivalry's match is fought under matters: a violent one at the boiling point adds escalation heat, a
##   grudge feud's blow-off under plain Standard rules lands flatter (see record_match_sides). The schedule helpers (get_upcoming_shows,
##   get_featured_on, get_days_unfed) feed the Storylines screen's Schedule & Card Flow tab.
##
## - (Phase 56) CROSS_PROMO, a Cross-Promotional Invasion / Rivalry: one of your wrestlers leads the fight against a rival promotion
##   (Storyline.rival_name; Storylines.start takes it in its `title_name` argument). It moves through a Press Conference segment, Raid
##   segments on their territory and a Showcase payoff match (a win repels them; a loss hands them the war - see _cross_promo_fallout, which
##   moves the rival's momentum). The segments earn extra heat the bigger the rival (_rival_heat), the storyline sells more tickets
##   (CROSS_PROMO_DRAW_FACTOR) and it lifts the TV rating of shows its lead is on (get_rating_bonus, read by Ratings.record_show).
##
## Called from: the Storylines screens, the event screen (segments, matches),
## GameState._process_new_week (weekly_update), MatchEngine (crowd bonus),
## Finances (draw bonus) and FreeAgency (a released wrestler ends their storylines).

## The two MASKED storylines. Both need a wrestler working under a mask (Wrestler.masked - see Personas.set_masked); both end by taking it off.
##  - MYSTERY ("Who's Behind the Mask?"): one masked newcomer. Promos, interviews and matches build intrigue; the last stage is a Reveal segment (not a match) where the
##    mask comes off. The reveal unmasks the persona (Personas.unmask: its fans are let down a little and you are prompted in the Inbox to give them a new look).
##  - UNMASKING ("Mask vs. Hair"): a masked wrestler and a rival. It builds like a Feud and pays off in a Mask vs. Hair stipulation match: the LOSER unmasks (or, if
##    they have no mask, has their head shaved) - a box-office draw, and the same prompt to give them a new look.
const MYSTERY: String = "Who's Behind the Mask?"
const UNMASKING: String = "Mask vs. Hair"
## The inter-promotional storyline (phase 56 - see the notes above).
const CROSS_PROMO: String = "Cross-Promotional Invasion / Rivalry"
## The multi-wrestler and comeback storylines (phase 62):
##  - FACTION_WAR: two tag teams / trios / stables at war (3-8 wrestlers since phase 67). Storylines.start takes the two FACTION NAMES as its
##    `participants`; it stores their members (Storyline.participants, split at Storyline.split) and the names (Storyline.groups). Any match
##    with members of both groups on opposite sides feeds it; the payoff is one of those, and the "winner" is the group that wins it.
##  - TRIANGLE: three wrestlers after the same thing - optionally a singles title (`title_name`). Any match with two of them on opposite
##    sides feeds it; the payoff needs all three on separate sides (a Triple Threat) - and, with a title at stake, that title.
##  - REDEMPTION: one wrestler climbing back after a long injury or a slump (is_redemption_candidate). Built like a Push - wins move it on,
##    a loss breaks the momentum - with a bigger lift when it lands.
const FACTION_WAR: String = "Tag / Faction War"
const TRIANGLE: String = "Triangle Feud"
const REDEMPTION: String = "Redemption / Return Arc"
## STABLE ANGLES (phase 67). Three GROUP storylines - two sides of several wrestlers each, kept in Storyline.participants split at
## Storyline.split (the first side before it, the second from it) with the side names in Storyline.groups:
##  - FACTION_WAR (above, expanded): stable vs stable, WAR_MIN_WRESTLERS-WAR_MAX_WRESTLERS between them. Skirmishes, then an Escalation
##    where violent stipulations add heat, then the War - a multi-man bout with most of both sides in it (a War Games, Elimination Chamber or
##    Elimination Rules payoff earns WAR_SPECTACLE_HEAT on top).
##  - INVASION ("Hostile Takeover / Invasion"): a rogue group (one of your factions, the first side) against the defenders - another group,
##    or LOCKER_ROOM (your top stars, picked when it starts - see get_invasion_defenders). Beatdowns first (only an Ambush or a Post-Match
##    Beatdown moves The Arrival on), then a Title Hijacking (any title match between the sides - the invaders winning the belt is a big
##    shot of heat), The Roster Unites, and a multi-man Showdown. The fallout hits the losing side hard (_group_fallout).
##  - MUTINY ("Internal Mutiny / Coup"): inside one stable - a rising member (participants[0]) against its leader (always at
##    participants[split]). After the Dissent, Picking Sides makes every other member choose (by who they get on with better -
##    _mutiny_take_sides); a Power Struggle between the sides; the Coup is a match with the challenger and the leader on opposite sides. The
##    challenger winning takes the stable over; losing gets them thrown out.
## In all three, every related match swings momentum across BOTH whole sides (_group_swing: the winners' side up, the losers' down, the
## factions' chemistry too), a Group Promo puts a whole side on the mic, and the end lifts the whole winning side.
const INVASION: String = "Hostile Takeover / Invasion"
const MUTINY: String = "Internal Mutiny / Coup"
## (Phase 86) Four more kinds:
##  - MENTOR ("The Mentor's Shadow"): a Protégé and a Mentor (participants in that order) - the mentor older (MENTOR_MIN_AGE+) or of higher
##    standing, the protégé younger or lower. They team first ("together" stages: only a match with both on the SAME side counts), the
##    resentment grows (each beat costs their bond MENTOR_RESENTMENT), the Parting of Ways is a Turn (the protégé turns) or a
##    Confrontation, and the payoff is them against each other - the protégé winning it is a star-making moment (MENTOR_PAYOFF_*).
##  - COEXIST ("Can They Co-Exist?"): two singles rivals forced to team, optionally around a tag title (`title_name`). Two "together"
##    stages, a Snapping Point (a Turn, a Confrontation or an Ambush), then a singles grudge match under COEXIST_PAYOFF_STIPS.
##  - MOLE ("The Mole / Infiltration"): a face infiltrator (participants[0], split 1) joins a heel stable of MOLE_MIN_STABLE+ (the rest; groups
##    = [the infiltrator, the stable]). They work WITH the stable at first ("together"), sabotaging it, the Reveal (an Ambush or a
##    Post-Match Beatdown) turns them on it (the stable's chemistry -MOLE_REVEAL_CHEMISTRY, the infiltrator thrown out of it), and the
##    Reckoning is the infiltrator (and anyone with them) against the stable.
##  - CORPORATE ("Corporate Mandate"): a heel authority group against a face rebel group (started from two group names, like a war).
##    Mandates, a Locker Room Rebellion of brawl segments, then a Final Stand that must be a CORPORATE payoff spectacle (WAR_PAYOFF_FORMATS
##    or WAR_PAYOFF_STIPS).
const MENTOR: String = "The Mentor's Shadow"
const COEXIST: String = "Can They Co-Exist?"
const MOLE: String = "The Mole / Infiltration"
const CORPORATE: String = "Corporate Mandate"
const GROUP_KINDS: Array[String] = [FACTION_WAR, INVASION, MUTINY, MOLE, CORPORATE]
## (Phase 86) The kinds whose early stages are fed by the participants TEAMING (a "together" stage) and whose payoff sets them against each other.
const TEAMED_KINDS: Array[String] = [MENTOR, COEXIST, MOLE]
const MENTOR_MIN_AGE: int = 32
const MENTOR_RESENTMENT: int = -5
const MENTOR_PAYOFF_POPULARITY: int = 6
const MENTOR_PAYOFF_MOMENTUM: int = 10
const COEXIST_PAYOFF_STIPS: Array[String] = ["Street Fight", "No Disqualification"]
const MOLE_MIN_STABLE: int = 3
const MOLE_REVEAL_CHEMISTRY: int = 15
## How many wrestlers a group storyline can have between its two sides.
const WAR_MIN_WRESTLERS: int = 3
const WAR_MAX_WRESTLERS: int = 8
## The defending side of an Invasion that isn't a group: your top stars, this many at most (and at least MIN), matching the invaders' size.
const LOCKER_ROOM: String = "The Locker Room"
const INVASION_DEFENDERS_MIN: int = 2
const INVASION_DEFENDERS_MAX: int = 4
## The spectacles a group war's payoff can be fought in for extra heat: these formats, or these stipulations.
const WAR_PAYOFF_FORMATS: Array[String] = ["War Games", "Elimination Chamber"]
const WAR_PAYOFF_STIPS: Array[String] = ["Elimination Rules"]
const WAR_SPECTACLE_HEAT: int = 8
## A group war's payoff needs this many of each side in it (or the whole side, if it is smaller).
const WAR_PAYOFF_PER_SIDE: int = 2
## Momentum each member of the winning (losing) side gains (loses) from a related match; chemistry each real faction gains (loses).
const GROUP_SWING: int = 1
const GROUP_CHEMISTRY_SWING: int = 1
## Invasion: extra heat when the invaders take a title in a hijacking.
const HIJACK_HEAT: int = 10
## A Redemption candidate: back from an injury of this many weeks or more within the last REDEMPTION_WINDOW_DAYS, or momentum this low.
const REDEMPTION_INJURY_WEEKS: int = 8
const REDEMPTION_WINDOW_DAYS: int = 120
const REDEMPTION_MOMENTUM: int = -10
## The kinds a push-style win streak drives.
const STREAK_KINDS: Array[String] = ["Push", REDEMPTION]
## (Phase 76) Two more kinds:
##  - LOVE_TRIANGLE: a Challenger, the Object of Affection and a Rival (participants in that order). Fed like a Triangle (any two of them
##    on opposite sides); Interferences moves on only with an Ambush, a Run-In Save or a Post-Match Beatdown; the payoff is a Triple
##    Threat with all three, or the Challenger against the Rival with the object of affection there as the special referee (either counts).
##  - INJURY_ANGLE: a Victim and an Attacker. The Assault (an Ambush or a Post-Match Beatdown) writes the victim off TV for
##    INJURY_ANGLE_OUT_DAYS (Wrestler.written_off_until_day - they can talk, not wrestle); the attacker's Taunting builds heat while they
##    are gone; The Return is the vengeance match, a bigger payoff (RETURN_HEAT) when the victim wins it.
const LOVE_TRIANGLE: String = "Love Triangle"
const INJURY_ANGLE: String = "Injury Angle"
const INJURY_ANGLE_OUT_DAYS: int = 21
const ASSAULT_HEAT: int = 6
const RETURN_HEAT: int = 8
## The three-person rivalries (fed by any two of them on opposite sides).
const THREE_WAY_KINDS: Array[String] = [TRIANGLE, LOVE_TRIANGLE]
## (Phase 76) Heat to merchandise: a wrestler in a storyline this hot sells MERCH_SURGE_HOT more merchandise, rising to MERCH_SURGE_RED_HOT
## at RED_HOT_HEAT and above (get_merch_surge - read by Finances.record_show and the royalties).
const MERCH_HOT_HEAT: int = 60
const RED_HOT_HEAT: int = 85
const MERCH_SURGE_HOT: float = 0.2
const MERCH_SURGE_RED_HOT: float = 0.5
## (Phase 76) The Suggest Storyline Card assistant (get_card_suggestions): at most this many suggestions, and at most this many rivalries
## and title defences among them.
const SUGGESTIONS_MAX: int = 8
## (Phase 78) Extra heat when a storyline match ends in one of MatchTypes.FEUD_FINISHES (see record_match_sides).
const DIRTY_FINISH_HEAT_MIN: int = 5
const DIRTY_FINISH_HEAT_MAX: int = 10
const SUGGESTED_RIVALRIES: int = 2
const SUGGESTED_DEFENCES: int = 3

## What each kind of storyline is. people: how many participants.
## stages: each has a name, the beats it needs, a hint shown to the player and,
## for the last one, payoff = true (only a match between the participants ends it).
const KINDS: Dictionary = {
	"Feud": {
		"people": 2,
		"blurb": "Two wrestlers who can't stand each other. Build the hatred with promos and confrontations, then settle it in a blow-off match.",
		"roles": ["Wrestler", "Rival"],
		"stages": [
			{"name": "Tension", "beats": 2, "hint": "Get them in each other's faces: promos, confrontations, ambushes, or a match."},
			{"name": "Escalation", "beats": 2, "hint": "Raise the stakes. Attacks and heated matches keep the heat climbing."},
			{"name": "Blow-off", "beats": 1, "payoff": true, "hint": "Book the blow-off match between them. The hotter the feud, the bigger the payoff."},
		],
	},
	"Title Chase": {
		"people": 2,
		"blurb": "A challenger goes after the champion's belt. Build the contender, then give them the title match.",
		"roles": ["Challenger", "Champion"],
		"stages": [
			{"name": "Contender", "beats": 2, "hint": "Establish the challenger: promos, confrontations with the champion, or matches."},
			{"name": "Build", "beats": 2, "hint": "The challenger closes in. Keep the champion and challenger in the same shows."},
			{"name": "Title Match", "beats": 1, "payoff": true, "hint": "Book the title match between them. Who wins is up to you."},
		],
	},
	"Betrayal": {
		"people": 2,
		"blurb": "A trusted ally turns on a friend. Sow the doubts, spring the turn, then let the victim get revenge.",
		"roles": ["Betrayer", "Victim"],
		"stages": [
			{"name": "Cracks", "beats": 2, "hint": "Show the friendship strain: promos and interviews work best."},
			{"name": "The Turn", "beats": 1, "turn": true, "hint": "Book the Turn segment. The betrayer switches sides on the spot."},
			{"name": "Fallout", "beats": 2, "hint": "The victim wants answers. Confrontations and ambushes suit this stage."},
			{"name": "Revenge Match", "beats": 1, "payoff": true, "hint": "Book the revenge match between them."},
		],
	},
	"Push": {
		"people": 1,
		"blurb": "Build a wrestler into a star with a run of wins. A loss breaks their momentum.",
		"roles": ["Wrestler"],
		"stages": [
			{"name": "Build", "beats": 2, "hint": "Give them winning matches. Promos add heat but don't move the push along."},
			{"name": "Momentum", "beats": 2, "hint": "Keep winning, ideally against bigger names."},
			{"name": "Breakthrough", "beats": 1, "payoff": true, "hint": "One more big win makes them a star."},
		],
	},
	MYSTERY: {
		"people": 1,
		"blurb": "A masked newcomer nobody can place. Feed the intrigue with promos, interviews and matches, let the fans speculate, then pull the mask off in a reveal. Needs a masked wrestler.",
		"roles": ["Masked Wrestler"],
		"stages": [
			{"name": "Intrigue", "beats": 2, "hint": "Tease the newcomer: promos, interviews and matches. The fans want to know who is under the mask."},
			{"name": "Speculation", "beats": 2, "hint": "The rumours fly. Keep feeding it with matches and promos."},
			{"name": "The Reveal", "beats": 1, "reveal": true, "hint": "Book the Reveal segment: the mask comes off. Only the Reveal pays it off - the hotter the mystery, the bigger the payoff."},
		],
	},
	UNMASKING: {
		"people": 2,
		"blurb": "A masked wrestler and a rival put everything on the line. Build the hatred, then settle it in a Mask vs. Hair match: the loser unmasks or has their head shaved. Needs a masked wrestler.",
		"roles": ["Masked Wrestler", "Rival"],
		"stages": [
			{"name": "Tension", "beats": 2, "hint": "Get them in each other's faces: promos, confrontations, ambushes, or a match."},
			{"name": "Escalation", "beats": 2, "hint": "Raise the stakes until nothing else will settle it."},
			{"name": "Mask vs. Hair", "beats": 1, "payoff": true, "stipulation": "Mask vs. Hair", "hint": "Book a Mask vs. Hair match between them. The loser pays. A big draw when it is hot."},
		],
	},
	# A stage with "segment" only moves on with that segment kind (other segments and matches still add heat).
	CROSS_PROMO: {
		"people": 1,
		"blurb": "Another promotion is coming for you. Your wrestler faces the press, leads raids on their turf, then defends your honour in a showcase match. The fans tune in to see it - and the rival feels the result.",
		"roles": ["Company Defender"],
		"stages": [
			{"name": "Press Conference", "beats": 1, "segment": "Press Conference", "hint": "Book a Press Conference segment: the war is declared in front of the media."},
			{"name": "Raids", "beats": 2, "segment": "Raid", "hint": "Book Raid segments: your wrestler storms the rival's shows and territory. Matches and promos keep the heat up."},
			{"name": "Showcase", "beats": 1, "payoff": true, "hint": "Book your wrestler in a showcase match - ideally on a big show. A win repels the invaders; a loss hands them the war."},
		],
	},
	# (Phase 62) "people": 0 - the members of the two groups, see FACTION_WAR. (Phase 67: 3-8 wrestlers, an escalation stage and a
	# multi-man war for the payoff - "all_in" here means enough of both sides, see _payoff_ready.)
	FACTION_WAR: {
		"people": 0,
		"blurb": "Two tag teams or stables at war. Weekly skirmishes between their members, escalating stipulations, then a multi-man war - War Games, an Elimination Chamber or an elimination tag - to settle it.",
		"roles": ["First group", "Second group"],
		"stages": [
			{"name": "Skirmishes", "beats": 2, "hint": "Members of the two groups on opposite sides: tag matches, singles matches, brawls, group promos."},
			{"name": "Escalation", "beats": 2, "escalating": true, "hint": "Raise the stakes: a violent stipulation (a Street Fight, a Cage...) adds heat to every clash."},
			{"name": "The War", "beats": 1, "payoff": true, "all_in": true, "hint": "Book the two units against each other, at least two a side (War Games, an Elimination Chamber or Elimination Rules make it an event). The side that wins takes the war."},
		],
	},
	# (Phase 67) Invaders (the first side) against the defenders (another group, or the locker room's top stars).
	INVASION: {
		"people": 0,
		"blurb": "A rogue stable declares war on the whole promotion. Beatdowns and run-ins, a title hijacking, then the roster unites for a final showdown. Win it and the invaders are finished; lose it and they run the place.",
		"roles": ["Invaders", "Defenders"],
		"stages": [
			{"name": "The Arrival", "beats": 2, "segments": ["Ambush", "Post-Match Beatdown"], "hint": "Book Ambushes and Post-Match Beatdowns: the invaders lay waste to the locker room. Matches add heat but don't move it on."},
			{"name": "Title Hijacking", "beats": 1, "hijack": true, "hint": "Put a title on the line between the two sides. If the invaders win it, the place goes wild."},
			{"name": "The Roster Unites", "beats": 2, "hint": "The defenders fight back together: matches between the sides, group promos, run-in saves."},
			{"name": "Showdown", "beats": 1, "payoff": true, "all_in": true, "hint": "Book the invaders against the defenders, at least two a side. Winner takes the promotion."},
		],
	},
	# (Phase 67) One stable: the challenger (participants[0]) against the leader (participants[split]); the rest choose a side mid-way.
	MUTINY: {
		"people": 0,
		"blurb": "A rising member of a stable challenges its leader. Dissent in the ranks, the members choose sides, a power struggle, then a coup: the winner runs the stable.",
		"roles": ["Challenger"],
		"stages": [
			{"name": "Dissent", "beats": 2, "hint": "Promos, confrontations and matches between the challenger and the leader."},
			{"name": "Picking Sides", "beats": 1, "sides": true, "hint": "One more beat and every member of the stable picks a side (by who they get on with)."},
			{"name": "Power Struggle", "beats": 2, "hint": "The two camps collide: matches between the sides, group promos."},
			{"name": "The Coup", "beats": 1, "payoff": true, "all_in": true, "hint": "Book the challenger against the leader (alone, or with their camps). The winner takes the stable."},
		],
	},
	TRIANGLE: {
		"people": 3,
		"blurb": "Three contenders, one prize - a title, or just bragging rights. Set them against each other, then settle it in a Triple Threat.",
		"roles": ["First contender", "Second contender", "Third contender"],
		"stages": [
			{"name": "Three-Way Tension", "beats": 2, "hint": "Any two of them on opposite sides: matches, confrontations, promos."},
			{"name": "Every Man for Himself", "beats": 2, "hint": "Keep all three in the mix."},
			{"name": "Triple Threat", "beats": 1, "payoff": true, "all_in": true, "hint": "Book all three against each other (a Triple Threat) - with the title on the line if there is one."},
		],
	},
	# (Phase 76) See LOVE_TRIANGLE / INJURY_ANGLE above.
	LOVE_TRIANGLE: {
		"people": 3,
		"blurb": "Two rivals and the one they both want. Jealousy, interference in each other's matches, a breaking point - then a Triple Threat, or the two rivals with the object of their affection as special referee.",
		"roles": ["Challenger", "Object of Affection", "Rival"],
		"stages": [
			{"name": "Courtship & Jealousy", "beats": 2, "hint": "Promos, interviews and confrontations: the challenger makes a move, the rival notices."},
			{"name": "Interferences", "beats": 2, "segments": ["Ambush", "Run-In Save", "Post-Match Beatdown"], "hint": "They get involved in each other's business: Ambushes, Run-In Saves and Post-Match Beatdowns move it on."},
			{"name": "Breaking Point", "beats": 1, "hint": "One more clash - a confrontation or a match - and nobody can stand it any more."},
			{"name": "Triple Threat / Special Ref", "beats": 1, "payoff": true, "love": true, "hint": "Book all three in a Triple Threat - or the challenger against the rival, with the object of affection as the special referee."},
		],
	},
	INJURY_ANGLE: {
		"people": 2,
		"blurb": "A vicious attack writes a wrestler off TV. While they are gone the attacker gloats; then the victim comes back for vengeance.",
		"roles": ["Victim", "Attacker"],
		"stages": [
			{"name": "The Assault", "beats": 1, "segments": ["Ambush", "Post-Match Beatdown"], "assault": true, "hint": "Book an Ambush or a Post-Match Beatdown: the attacker takes the victim out. They are written off TV for three weeks."},
			{"name": "Taunting & Heat Building", "beats": 2, "hint": "The attacker gloats: promos and interviews (and matches) build the heat while the victim is away."},
			{"name": "The Return & Vengeance", "beats": 1, "payoff": true, "hint": "Once the victim is back, book the vengeance match between them. A win for the victim is the big payoff."},
		],
	},
	# (Phase 86) See MENTOR / COEXIST / MOLE / CORPORATE above. "together": only a match with them on the same side moves the stage on;
	# "turn_ok": a Turn segment may be booked (and turns participants[0]); "stipulations": the payoff must be fought under one of these.
	MENTOR: {
		"people": 2,
		"blurb": "A veteran takes a young wrestler under their wing - until the student wants out of the teacher's shadow. Team them, let the resentment grow, split them, then settle it. The protégé winning the payoff makes a star.",
		"roles": ["Protégé", "Mentor"],
		"stages": [
			{"name": "Under the Wing", "beats": 2, "together": true, "hint": "Team them up: tag matches with both on the same side, and promos. A match against each other doesn't move it on."},
			{"name": "Growing Resentment", "beats": 2, "resentment": true, "hint": "The protégé chafes: promos, interviews, confrontations. Every beat strains their bond."},
			{"name": "The Parting of Ways", "beats": 1, "segments": ["Turn", "Confrontation"], "turn_ok": true, "hint": "Book a Turn (the protégé turns on the mentor) or a Confrontation: the partnership is over."},
			{"name": "The Payoff", "beats": 1, "payoff": true, "all_in": true, "hint": "Book them against each other. If the protégé wins, they step out of the shadow for good."},
		],
	},
	COEXIST: {
		"people": 2,
		"blurb": "Two singles wrestlers who can't stand each other are forced to team - maybe even with tag gold. Miscommunications, saves, a snapping point, then a Street Fight or No DQ blow-off between them.",
		"roles": ["First rival", "Second rival"],
		"stages": [
			{"name": "Unlikely Partners", "beats": 2, "together": true, "hint": "Team them: tag matches with both on the same side. Promos and interviews add heat."},
			{"name": "Defending the Gold", "beats": 2, "together": true, "hint": "Keep them teaming (title defences, if they hold one): every match together is a miscommunication - or a save."},
			{"name": "The Snapping Point", "beats": 1, "segments": ["Turn", "Confrontation", "Ambush"], "turn_ok": true, "hint": "Book the breakdown: a Turn, a Confrontation or an Ambush."},
			{"name": "The Blow-Off", "beats": 1, "payoff": true, "all_in": true, "stipulations": COEXIST_PAYOFF_STIPS, "hint": "Book them against each other in a Street Fight or a No Disqualification match."},
		],
	},
	MOLE: {
		"people": 0,
		"blurb": "A face joins a dominant heel stable - as a spy. They help it win while quietly sabotaging it, then reveal themselves and turn on it. The stable's chemistry is shattered; the reckoning settles it.",
		"roles": ["Infiltrator"],
		"stages": [
			{"name": "Swerve Initiation", "beats": 1, "together": true, "hint": "The infiltrator joins up: a match teaming with the stable, or a promo."},
			{"name": "Internal Sabotage", "beats": 2, "together": true, "hint": "Tag them with the stable: every match together is an 'accidental' miscommunication."},
			{"name": "The Reveal", "beats": 1, "segments": ["Ambush", "Post-Match Beatdown"], "mole_reveal": true, "hint": "Book an Ambush or a Post-Match Beatdown: the infiltrator turns on the stable, which falls apart."},
			{"name": "The Reckoning", "beats": 1, "payoff": true, "all_in": true, "hint": "Book the infiltrator against the stable (at least two of them) - a multi-man, War Games or a Street Fight."},
		],
	},
	CORPORATE: {
		"people": 0,
		"blurb": "The authority - a heel group backed by the office - makes the rules, and a face group refuses to follow them. Unfair mandates, a locker room rebellion, then a final stand in War Games, an Elimination Chamber or an elimination match.",
		"roles": ["The authority", "The rebels"],
		"stages": [
			{"name": "The Mandates", "beats": 2, "hint": "The authority stacks the deck: handicap matches and stipulations against the rebels. Any match between the sides counts."},
			{"name": "Locker Room Rebellion", "beats": 2, "segments": ["Ambush", "Confrontation", "Run-In Save", "Post-Match Beatdown"], "hint": "Brawls: Ambushes, Confrontations, Run-In Saves and Post-Match Beatdowns move it on."},
			{"name": "Final Stand", "beats": 1, "payoff": true, "all_in": true, "spectacle": true, "hint": "Book the two sides (at least two each) in War Games, an Elimination Chamber or an Elimination Rules match."},
		],
	},
	REDEMPTION: {
		"people": 1,
		"blurb": "A wrestler fighting back after a long injury or a losing run. Wins rebuild them; a loss knocks them back. Needs someone recently back from a long injury, or in a slump.",
		"roles": ["Wrestler"],
		"stages": [
			{"name": "The Comeback", "beats": 2, "hint": "Give them wins to rebuild their confidence."},
			{"name": "Climbing the Card", "beats": 2, "hint": "Bigger opponents, bigger wins."},
			{"name": "Redemption", "beats": 1, "payoff": true, "hint": "One more big win and they're all the way back."},
		],
	},
}

## Segment kinds. people: 1 = you pick which participant, 2 = both storyline
## participants take part. stats: how each participant's ability is measured
## (weights sum to 1). interviewer: the Interviewer's bonus applies.
const SEGMENT_KINDS: Dictionary = {
	"Promo": {
		"people": 1, "interviewer": true,
		"stats": {"mic_skills": 0.5, "charisma": 0.3, "star_power": 0.2},
		"blurb": "One wrestler cuts a promo. Mic skills and charisma matter most.",
	},
	"Interview": {
		"people": 1, "interviewer": true,
		"stats": {"mic_skills": 0.4, "charisma": 0.3, "composure": 0.15, "star_power": 0.15},
		"blurb": "A backstage interview. Composure counts as well as mic skills.",
	},
	"Confrontation": {
		"people": 2, "interviewer": false,
		"stats": {"charisma": 0.35, "star_power": 0.3, "mic_skills": 0.2, "aggression": 0.15},
		"blurb": "The two come face to face. Face vs heel makes for the best confrontations.",
	},
	"Ambush": {
		"people": 2, "interviewer": false,
		"stats": {"aggression": 0.35, "bravery": 0.2, "charisma": 0.2, "star_power": 0.25},
		"blurb": "A sneak attack. Aggression and star power sell it.",
	},
	"Turn": {
		"people": 2, "interviewer": false,
		"stats": {"charisma": 0.3, "star_power": 0.3, "aggression": 0.2, "mic_skills": 0.2},
		"blurb": "The betrayal itself (Betrayal storylines, at The Turn stage only).",
	},
	"Reveal": {
		"people": 1, "interviewer": false,
		"stats": {"charisma": 0.3, "star_power": 0.3, "mic_skills": 0.2, "flair": 0.2},
		"blurb": "The mask comes off (Who's Behind the Mask? storylines, at The Reveal stage only).",
	},
	# (Phase 67) A whole side of a group storyline on the mic: you pick who leads it, and everyone on their side joins them (see
	# get_segment_people). Only for GROUP_KINDS; a good one lifts that side's momentum, a bad one costs it.
	"Group Promo": {
		"people": 1, "interviewer": false, "group": true,
		"stats": {"mic_skills": 0.35, "charisma": 0.3, "star_power": 0.2, "leadership": 0.15},
		"blurb": "A whole stable cuts a promo together, led by the wrestler you pick. The leader's mic skills carry it; a good one fires the whole side up.",
	},
	# Cross-Promotional Invasion segments (phase 56): only for that kind of storyline (see get_available_segment_kinds / run_segment).
	"Press Conference": {
		"people": 1, "interviewer": false, "crosspromo": true,
		"stats": {"mic_skills": 0.4, "charisma": 0.3, "star_power": 0.2, "composure": 0.1},
		"blurb": "A press conference that declares war on another promotion. Mic skills and star power sell it.",
	},
	"Raid": {
		"people": 1, "interviewer": false, "crosspromo": true,
		"stats": {"aggression": 0.3, "star_power": 0.3, "bravery": 0.2, "charisma": 0.2},
		"blurb": "Your wrestler storms the rival's show or territory. Aggression and star power make the footage.",
	},
	# The POST-MATCH kinds (see Angles): booked on a match, not chosen for a storyline, so they are not in get_available_segment_kinds.
	"Post-Match Beatdown": {
		"people": 2, "interviewer": false, "postmatch": true,
		"stats": {"aggression": 0.35, "star_power": 0.25, "charisma": 0.2, "bravery": 0.2},
		"blurb": "The winners keep attacking after the bell. Heels beating down faces makes the most of it.",
	},
	"Run-In Save": {
		"people": 2, "interviewer": false, "postmatch": true,
		"stats": {"charisma": 0.3, "star_power": 0.3, "aggression": 0.2, "bravery": 0.2},
		"blurb": "Someone from the back runs in to save the beaten wrestlers. A big pop for the saviour.",
	},
	"Staredown": {
		"people": 2, "interviewer": false, "postmatch": true,
		"stats": {"charisma": 0.35, "star_power": 0.35, "mic_skills": 0.1, "composure": 0.2},
		"blurb": "The winner and someone who has come out to watch stare each other down: a challenge without a word said.",
	},
}

## INTENTS - what a Promo or an Interview is FOR. A segment may carry "intent" (a key here) and, where `needs` says so, a "target" (a wrestler's real name) and, for
## Build Upcoming Match, "target_show" (the name of the show the match is on). No intent = a segment that just fills the show (as before). The effects are worked out
## when the segment is run, from how well it went (see apply_intent).
const INTENT_NONE: String = "No particular aim"
const INTENTS: Dictionary = {
	"Hype Self": {
		"needs": "", "target_label": "",
		"blurb": "Sell yourself: the wrestler's own momentum climbs with a good promo (and a bad one costs them), and a great one wins a few fans.",
	},
	"Put Opponent Over": {
		"needs": "wrestler", "target_label": "Puts over",
		"blurb": "Talk up the opponent: their popularity and momentum rise, at the cost of the speaker's own momentum. A selfless veteran doesn't mind.",
	},
	"Build Upcoming Match": {
		"needs": "match", "target_label": "Upcoming match",
		"blurb": "Sell a match still to come: it gets a hotter crowd when it is run (and any storyline behind it a shot of heat). Needs a match booked on a coming show.",
	},
	"Call Out Talent": {
		"needs": "wrestler", "target_label": "Calls out",
		"blurb": "Challenge someone. A good call-out (3 stars or better) seeds a feud - or a title chase if they are a champion - if a storyline can be started; a poor one falls flat.",
	},
}
const INTENT_NAMES: Array[String] = ["Hype Self", "Put Opponent Over", "Build Upcoming Match", "Call Out Talent"]
## Kinds of segment that can have an intent (or need an Interviewer).
const TALKING_KINDS: Array[String] = ["Promo", "Interview"]
const CALL_OUT_MIN_STARS: float = 3.0
## Build Upcoming Match: crowd stars per segment star added to the match, and the most a match can be hyped.
const HYPE_PER_STAR: float = 0.1
const MAX_HYPE: float = 0.5
## Mask vs. Hair: the storyline's draw counts this many times over while it is at its payoff stage (the match is billed as the event).
const UNMASKING_DRAW_FACTOR: float = 2.0
## Cross-Promotional Invasion: its draw counts this many times over, and it lifts the TV rating of a show its lead is on by up to
## CROSS_PROMO_RATING_MAX (at 100 heat; half as much again at the Showcase).
const CROSS_PROMO_DRAW_FACTOR: float = 1.5
const CROSS_PROMO_RATING_MAX: float = 0.15

## Most storylines that can be running at once, by promotion tier (writers add more).
const MAX_ACTIVE: Dictionary = {"Global": 8, "National": 6, "Regional": 4, "Independent": 3}
const MAX_PER_WRESTLER: int = 2
const HISTORY_KEPT: int = 30
const LOG_LENGTH: int = 25

const START_HEAT: int = 25
## Grade thresholds on the final heat.
const GRADE_CLASSIC: int = 75
const GRADE_SUCCESS: int = 50
const GRADE_MIXED: int = 25


# --- Reading ------------------------------------------------------------------------

static func get_active() -> Array[Storyline]:
	var active: Array[Storyline] = []
	for story in GameState.storylines:
		if story.is_active():
			active.append(story)
	return active


## Finished storylines (completed or cancelled), newest first.
static func get_history() -> Array[Storyline]:
	var history: Array[Storyline] = []
	for story in GameState.storylines:
		if not story.is_active():
			history.append(story)
	history.reverse()
	return history


static func get_max_active() -> int:
	var tier_name: String = GameState.promotion.tier
	return int(MAX_ACTIVE.get(tier_name, MAX_ACTIVE["Independent"])) + Staff.get_storyline_slot_bonus()


static func get_stages(story: Storyline) -> Array:
	return KINDS[story.kind]["stages"]


static func get_stage(story: Storyline) -> Dictionary:
	var stages: Array = get_stages(story)
	return stages[clampi(story.stage, 0, stages.size() - 1)]


static func is_payoff_stage(story: Storyline) -> bool:
	return bool(get_stage(story).get("payoff", false))


## Fans' interest as a tier index 0 (Cold) to 4 (Red Hot).
static func get_heat_index(heat: int) -> int:
	return GameState.get_tier_index(heat)


static func get_heat_label(heat: int) -> String:
	return ["Cold", "Cool", "Warm", "Hot", "Red Hot"][get_heat_index(heat)]


## Every active storyline this wrestler is part of.
static func get_for_wrestler(wrestler_name: String) -> Array[Storyline]:
	var found: Array[Storyline] = []
	for story in get_active():
		if story.participants.has(wrestler_name):
			found.append(story)
	return found


## (Phase 62) How many different sides of a match `names` are spread over (0 if none of them is in it).
static func _distinct_sides(names: Array, sides: Array) -> int:
	var used: Dictionary = {}
	for i in range(sides.size()):
		for wrestler_name in names:
			if (sides[i] as Array).has(wrestler_name):
				used[i] = true
	return used.size()


## (Phase 62) Where a Faction War's two groups sit in a match: [a side with a first-group member, a different side with a second-group
## member], or [-1, -1] if they aren't on opposite sides.
static func _war_sides(story: Storyline, sides: Array) -> Array[int]:
	var first: Array = story.participants.slice(0, story.split)
	var second: Array = story.participants.slice(story.split)
	for i in range(sides.size()):
		for j in range(sides.size()):
			if i == j:
				continue
			var a_here: bool = false
			for wrestler_name in first:
				if (sides[i] as Array).has(wrestler_name):
					a_here = true
			var b_there: bool = false
			for wrestler_name in second:
				if (sides[j] as Array).has(wrestler_name):
					b_there = true
			if a_here and b_there:
				return [i, j] as Array[int]
	return [-1, -1] as Array[int]


## (Phase 62) The group (faction name) a Faction War participant fights for ("" if they aren't one). (Phase 67) Any group storyline: an
## Invasion's invaders or defenders, a Mutiny's "X's rebels" / "Y's loyalists".
static func get_war_group(story: Storyline, wrestler_name: String) -> String:
	var index: int = story.participants.find(wrestler_name)
	if index < 0:
		return ""
	var first: bool = index < story.split
	# (Phase 86) A Mole's first side is just the infiltrator (and nobody fights for them by name).
	if story.kind == MOLE and first:
		return story.participants[0]
	if story.kind == MUTINY:
		return ("%s's rebels" % story.participants[0]) if first else ("%s's loyalists" % story.participants[mini(story.split, story.participants.size() - 1)])
	if story.groups.size() < 2:
		return ""
	return story.groups[0] if first else story.groups[1]


## (Phase 67) One side of a group storyline: 0 = the first (participants before `split`), 1 = the second.
static func get_side_members(story: Storyline, side: int) -> Array[String]:
	var members: Array[String] = []
	members.assign(story.participants.slice(0, story.split) if side == 0 else story.participants.slice(story.split))
	return members


## (Phase 67) Is this match a group storyline's payoff? Enough of both sides on opposite sides (WAR_PAYOFF_PER_SIDE each, or the whole side
## if smaller) - for a Mutiny, the challenger and the leader themselves on opposite sides.
static func _payoff_ready(story: Storyline, sides: Array) -> bool:
	if story.kind == MUTINY:
		var leader: String = story.participants[mini(story.split, story.participants.size() - 1)]
		for i in range(sides.size()):
			for j in range(sides.size()):
				if i != j and (sides[i] as Array).has(story.participants[0]) and (sides[j] as Array).has(leader):
					return true
		return false
	var where: Array[int] = _war_sides(story, sides)
	if where[0] < 0:
		return false
	for pair in [[0, where[0]], [1, where[1]]]:
		var members: Array[String] = get_side_members(story, int(pair[0]))
		var present: int = 0
		for member in members:
			if (sides[int(pair[1])] as Array).has(member):
				present += 1
		if present < mini(WAR_PAYOFF_PER_SIDE, members.size()):
			return false
	return true


## (Phase 76) Does this match pay off a Love Triangle: all three on separate sides, or the Challenger (participants[0]) and the Rival
## (participants[2]) on opposite sides - the object of affection stands in the middle as the special referee.
static func is_love_payoff(story: Storyline, sides: Array) -> bool:
	if _distinct_sides(story.participants, sides) >= 3:
		return true
	if story.participants.size() < 3:
		return false
	var challenger_side: int = -1
	var rival_side: int = -1
	for i in range(sides.size()):
		if (sides[i] as Array).has(story.participants[0]):
			challenger_side = i
		if (sides[i] as Array).has(story.participants[2]):
			rival_side = i
	return challenger_side >= 0 and rival_side >= 0 and challenger_side != rival_side


## (Phase 86) Is this a "together" stage (a TEAMED_KINDS storyline before its split - see KINDS)?
static func is_together_stage(story: Storyline) -> bool:
	return bool(get_stage(story).get("together", false))


## (Phase 86) Where a TEAMED_KINDS storyline's people sit in a match: "together" (for a Mentor or Co-Exist story both on one side; for a
## Mole the infiltrator on the same side as a stable member), "apart" (opposite sides - for a Mole, _payoff_ready's infiltrator against
## enough of the stable) or "" (not both in it).
static func get_teamed_position(story: Storyline, sides: Array) -> String:
	var first_side: int = -1
	for i in range(sides.size()):
		if (sides[i] as Array).has(story.participants[0]):
			first_side = i
	if first_side < 0:
		return ""
	var others: Array = story.participants.slice(1) if story.kind != MOLE else get_side_members(story, 1)
	var with_them: bool = false
	var against_them: bool = false
	for i in range(sides.size()):
		for other in others:
			if (sides[i] as Array).has(other):
				if i == first_side:
					with_them = true
				else:
					against_them = true
	if with_them and not against_them:
		return "together"
	if against_them:
		return "apart"
	return ""


## (Phase 86) A group's leaning: "Heel" or "Face" if most of these wrestlers are, else "".
static func get_group_alignment(members: Array) -> String:
	var heels: int = 0
	var faces: int = 0
	for member in members:
		var w: Wrestler = GameState.get_wrestler_by_name(String(member))
		if w == null:
			continue
		if w.disposition == "Heel":
			heels += 1
		elif w.disposition == "Face":
			faces += 1
	if heels * 2 > members.size():
		return "Heel"
	if faces * 2 > members.size():
		return "Face"
	return ""


## (Phase 86) "" if this pair can be a Mentor's Shadow (protégé, mentor), or why not: the mentor MENTOR_MIN_AGE or older or of higher
## standing (_standing), and the protégé younger or of lower standing.
static func check_mentor_pair(protege: Wrestler, mentor: Wrestler) -> String:
	if protege == null or mentor == null:
		return "Pick a protégé and a mentor."
	if mentor.age < MENTOR_MIN_AGE and _standing(mentor) <= _standing(protege):
		return "%s is neither a veteran (%d+) nor of higher standing than %s." % [mentor.wrestler_name, MENTOR_MIN_AGE, protege.wrestler_name]
	if protege.age >= mentor.age and _standing(protege) >= _standing(mentor):
		return "%s is neither younger nor lower on the card than %s." % [protege.wrestler_name, mentor.wrestler_name]
	return ""


## (Phase 86) "" if these people could be booked against each other as far as gender goes: not mixed, or mixed with the promotion's
## intergender policy allowing it (Divisions.check_mixed) and every one of them willing (Wrestler.will_do("intergender")).
static func check_intergender_pair(names: Array) -> String:
	if not Divisions.is_mixed(names):
		return ""
	var policy: String = Divisions.check_mixed(names)
	if policy != "":
		return policy
	for person in names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(person))
		if w != null and not w.will_do("intergender"):
			return "%s won't wrestle someone of the other gender." % w.wrestler_name
	return ""


## (Phase 86) Are these two already a tag team together?
static func are_tag_partners(a: Wrestler, b: Wrestler) -> bool:
	return a != null and b != null and a.tag_team_name != "" and a.tag_team_name == b.tag_team_name


## (Phase 86) The heel stables a Mole could infiltrate: Stables of MOLE_MIN_STABLE+ members on the roster, mostly heels.
static func get_mole_targets() -> Array[Faction]:
	var found: Array[Faction] = []
	for faction in GameState.factions:
		if faction.kind != "Stable":
			continue
		var members: Array = get_war_members(faction.faction_name, "")[0]
		if members.size() >= MOLE_MIN_STABLE and get_group_alignment(members) == "Heel":
			found.append(faction)
	return found


## (Phase 76) Is this wrestler written off TV by an Injury Angle right now (Wrestler.written_off_until_day)?
static func is_written_off(w: Wrestler) -> bool:
	return w != null and w.written_off_until_day >= 0 and GameState.get_total_days_elapsed() < w.written_off_until_day


## (Phase 76) How much more merchandise a wrestler sells from their hottest active storyline: nothing under MERCH_HOT_HEAT, MERCH_SURGE_HOT
## there, rising to MERCH_SURGE_RED_HOT at RED_HOT_HEAT and above.
static func get_merch_surge(wrestler_name: String) -> float:
	var best: int = 0
	for story in get_active():
		if story.participants.has(wrestler_name):
			best = maxi(best, story.heat)
	if best < MERCH_HOT_HEAT:
		return 0.0
	if best >= RED_HOT_HEAT:
		return MERCH_SURGE_RED_HOT
	return MERCH_SURGE_HOT + (MERCH_SURGE_RED_HOT - MERCH_SURGE_HOT) * float(best - MERCH_HOT_HEAT) / float(RED_HOT_HEAT - MERCH_HOT_HEAT)


## (Phase 62) In a slump (momentum REDEMPTION_MOMENTUM or lower), or back from a long injury: fit again, with a serious injury on their
## record, and their latest injury between REDEMPTION_INJURY_WEEKS and (the longest serious injury, 40 weeks) + REDEMPTION_WINDOW_DAYS
## ago. (How long each injury lasted isn't recorded, so "long" is judged from how long ago it began.)
static func is_redemption_candidate(w: Wrestler) -> bool:
	if w.momentum <= REDEMPTION_MOMENTUM:
		return true
	if w.is_injured or w.serious_injuries <= 0 or w.injury_dates.is_empty():
		return false
	var since: int = GameState.get_total_days_elapsed() - w.injury_dates[-1]
	return since >= REDEMPTION_INJURY_WEEKS * 7 and since <= 40 * 7 + REDEMPTION_WINDOW_DAYS


## Active storylines a 1v1 between these two would feed (see find_related_sides).
static func find_related(name_a: String, name_b: String) -> Array[Storyline]:
	return find_related_sides([[name_a], [name_b]])


## Active storylines a match with these sides (arrays of wrestler names) would
## feed: a Feud or Title Chase whose two participants are on DIFFERENT sides, a
## Betrayal whose two are both in the match (any sides), and a Push of anyone in it.
static func find_related_sides(sides: Array) -> Array[Storyline]:
	var related: Array[Storyline] = []
	for story in get_active():
		# A storyline about one wrestler (a Push, a mystery) is fed by any match they are in.
		if int(KINDS[story.kind]["people"]) == 1:
			for side in sides:
				if side.has(story.participants[0]):
					related.append(story)
					break
			continue
		# (Phase 86) A Mentor's Shadow, a Co-Exist or a Mole is fed by its people teaming as well as fighting (get_teamed_position).
		if TEAMED_KINDS.has(story.kind):
			if get_teamed_position(story, sides) != "":
				related.append(story)
			continue
		# (Phase 62) A war between two groups, or a three-way rivalry: fed when members sit on different sides (see _distinct_sides).
		# (Phase 67: any group storyline - a war, an invasion, a mutiny - when the two sides meet.)
		if GROUP_KINDS.has(story.kind):
			if _war_sides(story, sides)[0] >= 0:
				related.append(story)
			continue
		if THREE_WAY_KINDS.has(story.kind):
			if _distinct_sides(story.participants, sides) >= 2:
				related.append(story)
			continue
		var side_of: Array[int] = []
		for participant in story.participants:
			var found: int = -1
			for i in range(sides.size()):
				if sides[i].has(participant):
					found = i
			side_of.append(found)
		if side_of.has(-1):
			continue
		if story.kind == "Betrayal" or side_of[0] != side_of[1]:
			related.append(story)
	return related


## Extra crowd reaction points (0-100 scale) for a match between these two,
## from any hot storyline they share. Payoff matches are hotter still.
static func get_match_bonus(wrestler_a: Wrestler, wrestler_b: Wrestler) -> float:
	return get_match_bonus_sides([[wrestler_a.wrestler_name], [wrestler_b.wrestler_name]])


## The same for any match, given its sides as arrays of wrestler names.
static func get_match_bonus_sides(sides: Array) -> float:
	var best: float = 0.0
	for story in find_related_sides(sides):
		var bonus: float
		if int(KINDS[story.kind]["people"]) == 1:
			bonus = story.heat * 0.06
		else:
			bonus = story.heat * 0.15
			if is_payoff_stage(story):
				bonus *= 1.4
			# (Phase 67) A war is bigger with more of it in the ring: +5% for every member of either side beyond two, up to +30%.
			if GROUP_KINDS.has(story.kind):
				bonus *= 1.0 + minf(0.05 * maxi(_distinct_members(story, sides) - 2, 0), 0.3)
		best = maxf(best, bonus)
	return best


## (Phase 67) How many of a storyline's participants are in a match.
static func _distinct_members(story: Storyline, sides: Array) -> int:
	var count: int = 0
	for participant in story.participants:
		for side in sides:
			if (side as Array).has(participant):
				count += 1
				break
	return count


## Extra draw (0-0.2, on the same 0-1 scale as average popularity) for a show
## featuring these wrestlers: hot storylines sell tickets. Works out from the
## names on the card BEFORE the show runs, since tickets go on sale in advance.
static func get_draw_bonus(wrestler_names: Array[String]) -> float:
	var total: float = 0.0
	for story in get_active():
		var everyone_on_card: bool = true
		for participant in story.participants:
			if not wrestler_names.has(participant):
				everyone_on_card = false
		if everyone_on_card:
			# A Mask vs. Hair match is an event in itself: billed as the payoff, it sells a lot of tickets.
			var billed: float = UNMASKING_DRAW_FACTOR if story.kind == UNMASKING and is_payoff_stage(story) else 1.0
			# ...and so is a war with another promotion.
			if story.kind == CROSS_PROMO:
				billed = CROSS_PROMO_DRAW_FACTOR
			total += story.heat / 100.0 * 0.12 * billed
	return minf(total, 0.2)


## How much a Cross-Promotional Invasion lifts this show's TV rating (a fraction: 0.1 = +10%): the hottest one whose lead is on the card,
## heat / 100 × CROSS_PROMO_RATING_MAX, half as much again at (or just after, on the same day) its Showcase. For Ratings.record_show, which runs
## after the show's matches - so a storyline its own payoff has just completed today still counts.
static func get_rating_bonus(show: Show) -> float:
	var names: Array[String] = Market.get_card_names(show)
	var today: int = GameState.get_total_days_elapsed()
	var best: float = 0.0
	for story in GameState.storylines:
		if story.kind != CROSS_PROMO or story.participants.is_empty() or not names.has(story.participants[0]):
			continue
		if not story.is_active() and not (story.status == "Completed" and story.end_total_days == today):
			continue
		best = maxf(best, story.heat / 100.0 * CROSS_PROMO_RATING_MAX * (1.5 if is_payoff_stage(story) else 1.0))
	return best


# --- Starting a storyline ------------------------------------------------------------

## The name a new storyline gets unless you type your own.
static func default_name(kind: String, participants: Array[String], title_name: String = "") -> String:
	match kind:
		"Feud":
			return "%s vs %s" % [participants[0], participants[1]]
		"Title Chase":
			return "%s's Quest for the %s" % [participants[0], title_name]
		"Betrayal":
			return "The Betrayal of %s" % participants[1]
		"Push":
			return "The Rise of %s" % participants[0]
		MYSTERY:
			return "Who Is %s?" % Personas.display(participants[0])
		UNMASKING:
			return "%s vs %s: Mask vs. Hair" % [Personas.display(participants[0]), Personas.display(participants[1])]
		CROSS_PROMO:
			# (For this kind the third argument is the targeted rival.)
			return "The %s Invasion" % title_name if title_name != "" else "%s's War" % Personas.display(participants[0])
		FACTION_WAR:
			# (For this kind the participants are the two groups' names.)
			return "%s vs %s: War" % [participants[0], participants[1]]
		INVASION:
			# (The invading group's name, then the defenders' - a group, or LOCKER_ROOM.)
			return ("%s Invasion" if participants[0].begins_with("The ") else "The %s Invasion") % participants[0]
		MUTINY:
			# (The stable's name, then the challenger.)
			return "Mutiny in %s" % participants[0] if participants.size() < 2 else "%s's Coup: Mutiny in %s" % [participants[1], participants[0]]
		TRIANGLE:
			return ("Three Way for the %s" % title_name) if title_name != "" else "%s vs %s vs %s" % [participants[0], participants[1], participants[2]]
		LOVE_TRIANGLE:
			return "%s, %s and %s: A Love Triangle" % [participants[0], participants[1], participants[2]]
		INJURY_ANGLE:
			return "%s's Revenge on %s" % [participants[0], participants[1]]
		REDEMPTION:
			return "The Redemption of %s" % participants[0]
		MENTOR:
			return "%s in %s's Shadow" % [participants[0], participants[1]]
		COEXIST:
			return "%s & %s: Can They Co-Exist?" % [participants[0], participants[1]]
		MOLE:
			# (The stable's name, then the infiltrator - like a Mutiny.)
			return "The Mole in %s" % participants[0] if participants.size() < 2 else "%s: The Mole in %s" % [participants[1], participants[0]]
		CORPORATE:
			return "%s vs %s: Corporate Mandate" % [participants[0], participants[1]]
	return " vs ".join(participants)


## (Phase 62) The members a Faction War between these two groups would have: [first group's, second group's] (an empty list for a group
## that doesn't exist).
static func get_war_members(group_a: String, group_b: String) -> Array:
	var result: Array = []
	for group_name in [group_a, group_b]:
		var members: Array[String] = []
		var faction: Faction = Factions.find_by_name(group_name)
		if faction != null:
			for member in faction.members:
				if GameState.get_wrestler_by_name(member) != null:
					members.append(member)
		result.append(members)
	return result


## Returns "" if this storyline could start, or the reason it can't. `allow_enemies`: skip the "refuses to work with" check - a wrestler
## who DEMANDS a feud with someone they can't stand (Requests "demand_feud") wants exactly that, so it can't be the reason it's refused.
static func check_can_start(kind: String, participants: Array[String], title_name: String = "", allow_enemies: bool = false) -> String:
	if not KINDS.has(kind):
		return "Pick a kind of storyline."
	# (Phase 62) A Faction War is started from two GROUP names and checked on their members. (Phase 67: an Invasion from the invaders'
	# group and the defenders' - a group or LOCKER_ROOM; a Mutiny from the stable and its challenger.)
	if kind == FACTION_WAR:
		return _check_faction_war(participants)
	if kind == INVASION:
		return _check_invasion(participants)
	if kind == MUTINY:
		return _check_mutiny(participants)
	if kind == MOLE:
		return _check_mole(participants)
	if kind == CORPORATE:
		return _check_corporate(participants)
	var people: int = int(KINDS[kind]["people"])
	if participants.size() != people:
		return "This kind of storyline needs %s." % UITheme.plural(people, "wrestler")
	for i in range(participants.size()):
		if GameState.get_wrestler_by_name(participants[i]) == null:
			return "%s isn't on your roster." % participants[i]
		if participants.find(participants[i]) != i:
			return "Pick two different wrestlers."
	if get_active().size() >= get_max_active():
		return "You're already running %s (the most you can handle - Writers help)." % UITheme.plural(get_max_active(), "storyline")
	for participant in participants:
		if get_for_wrestler(participant).size() >= MAX_PER_WRESTLER:
			return "%s is already in %d storylines." % [participant, MAX_PER_WRESTLER]
	if people == 2:
		var refusal: String = "" if allow_enemies else Relationships.get_refusal(participants)
		if refusal != "":
			return refusal
		for story in get_active():
			if story.participants.has(participants[0]) and story.participants.has(participants[1]):
				return "%s and %s already have a storyline together." % [participants[0], participants[1]]
	# (Phase 62) Three who can all work together, not already in a triangle together, and - with a title - all able to hold it.
	if kind == TRIANGLE:
		var refusal: String = "" if allow_enemies else Relationships.get_refusal(participants)
		if refusal != "":
			return refusal
		for story in get_active():
			if story.kind == TRIANGLE and story.participants.has(participants[0]) and story.participants.has(participants[1]) and story.participants.has(participants[2]):
				return "Those three already have a triangle."
		if title_name != "":
			var prize: Title = _find_title(title_name)
			if prize == null or not prize.is_active or prize.is_team_title():
				return "Pick a singles title for them to fight over (or none)."
			for participant in participants:
				var contender: Wrestler = GameState.get_wrestler_by_name(participant)
				if contender != null and not Divisions.can_hold(contender, prize):
					return "%s can't hold the %s." % [participant, title_name]
	# (Phase 76) Three who can work together, not already in a love triangle together.
	if kind == LOVE_TRIANGLE:
		var refusal: String = "" if allow_enemies else Relationships.get_refusal(participants)
		if refusal != "":
			return refusal
		for story in get_active():
			if story.kind == LOVE_TRIANGLE and story.participants.has(participants[0]) and story.participants.has(participants[1]) and story.participants.has(participants[2]):
				return "Those three already have a love triangle."
	# (Phase 76) The victim of an Injury Angle has to be fit to take the assault.
	if kind == INJURY_ANGLE:
		var victim: Wrestler = GameState.get_wrestler_by_name(participants[0])
		if victim != null and (victim.is_injured or is_written_off(victim)):
			return "%s has to be fit to be taken out." % participants[0]
	# (Phase 86) A Mentor's Shadow needs a real gap between them; a Co-Exist two fit singles workers who aren't a team already (and, with
	# a title, a tag title). Both end in a match between the two, so a mixed pair needs the intergender policy and both workers willing.
	if kind == MENTOR or kind == COEXIST:
		var gender_problem: String = check_intergender_pair(participants)
		if gender_problem != "":
			return gender_problem
	if kind == MENTOR:
		var mentor_problem: String = check_mentor_pair(GameState.get_wrestler_by_name(participants[0]), GameState.get_wrestler_by_name(participants[1]))
		if mentor_problem != "":
			return mentor_problem
	if kind == COEXIST:
		var first_rival: Wrestler = GameState.get_wrestler_by_name(participants[0])
		var second_rival: Wrestler = GameState.get_wrestler_by_name(participants[1])
		for rival_w in [first_rival, second_rival]:
			if rival_w.is_injured or is_written_off(rival_w) or Resistance.is_walked_out(rival_w):
				return "%s has to be fit and on TV to be forced into a team." % rival_w.wrestler_name
		if are_tag_partners(first_rival, second_rival):
			return "%s and %s are already a tag team." % [participants[0], participants[1]]
		if title_name != "":
			var gold: Title = _find_title(title_name)
			if gold == null or not gold.is_active or not gold.is_team_title():
				return "Pick a tag title for them (or none)."
	if kind == REDEMPTION:
		var comeback: Wrestler = GameState.get_wrestler_by_name(participants[0])
		if comeback != null and not is_redemption_candidate(comeback):
			return "%s isn't coming back from a long injury or a slump." % participants[0]
		for story in get_for_wrestler(participants[0]):
			if STREAK_KINDS.has(story.kind):
				return "%s is already on a push or a comeback." % participants[0]
	if kind == "Push":
		for story in get_for_wrestler(participants[0]):
			if story.kind == "Push":
				return "%s is already being pushed." % participants[0]
	if kind == MYSTERY or kind == UNMASKING:
		var masked_one: Wrestler = GameState.get_wrestler_by_name(participants[0])
		if masked_one == null or not masked_one.masked:
			return "%s isn't wearing a mask. Put one on from their profile (Ring Name and Personas) first." % participants[0]
		for story in get_for_wrestler(participants[0]):
			if story.kind == MYSTERY or story.kind == UNMASKING:
				return "%s is already in a masked storyline." % participants[0]
	if kind == "Title Chase":
		var title: Title = _find_title(title_name)
		if title == null or not title.is_active or title.is_team_title():
			return "Pick a singles title to chase."
		if title.is_vacant or not title.holder_names.has(participants[1]):
			return "%s doesn't hold the %s." % [participants[1], title_name]
		var challenger: Wrestler = GameState.get_wrestler_by_name(participants[0])
		if challenger != null and not Divisions.can_hold(challenger, title):
			return "%s can't hold the %s." % [participants[0], title_name]
		for story in get_active():
			if story.kind == "Title Chase" and story.title_name == title_name and story.participants[0] == participants[0]:
				return "%s is already chasing that title." % participants[0]
	if kind == CROSS_PROMO:
		# (For this kind `title_name` is the targeted rival.)
		var rival: Rival = Rivals.find(title_name)
		if rival == null or rival.folded:
			return "Pick a rival promotion to go to war with."
		for story in get_active():
			if story.kind != CROSS_PROMO:
				continue
			if story.rival_name == title_name:
				return "You're already at war with %s." % title_name
			if story.participants[0] == participants[0]:
				return "%s is already leading a war with another promotion." % participants[0]
	return ""


## (Phase 62) "" if these two groups could go to war, or why not: two different existing groups, each with at least one member on the roster,
## no one in both, WAR_MIN_WRESTLERS-WAR_MAX_WRESTLERS between them (phase 67; 2-6 before), room for another storyline and for each member,
## and no war between them already.
static func _check_faction_war(groups: Array[String]) -> String:
	if groups.size() != 2 or groups[0] == groups[1]:
		return "Pick two different tag teams or stables."
	var members: Array = get_war_members(groups[0], groups[1])
	if (members[0] as Array).is_empty() or (members[1] as Array).is_empty():
		return "Both groups need members on your roster."
	var problem: String = _check_sides(members[0], members[1])
	if problem != "":
		return problem
	for story in get_active():
		if story.kind == FACTION_WAR and story.groups.has(groups[0]) and story.groups.has(groups[1]):
			return "%s and %s are already at war." % [groups[0], groups[1]]
	return ""


## (Phase 67) The checks every group storyline shares, on its two sides (wrestler names): nobody on both, WAR_MIN_WRESTLERS to
## WAR_MAX_WRESTLERS between them, room for another storyline, and room for each of them.
static func _check_sides(first: Array, second: Array) -> String:
	var everyone: Array[String] = []
	for side in [first, second]:
		for member in side:
			if everyone.has(member):
				return "%s can't be on both sides." % member
			everyone.append(member)
	if everyone.size() < WAR_MIN_WRESTLERS or everyone.size() > WAR_MAX_WRESTLERS:
		return "A group storyline needs %d to %d wrestlers between the two sides (this has %d)." % [WAR_MIN_WRESTLERS, WAR_MAX_WRESTLERS, everyone.size()]
	if get_active().size() >= get_max_active():
		return "You're already running %s (the most you can handle - Writers help)." % UITheme.plural(get_max_active(), "storyline")
	for member in everyone:
		if get_for_wrestler(member).size() >= MAX_PER_WRESTLER:
			return "%s is already in %d storylines." % [member, MAX_PER_WRESTLER]
	return ""


## (Phase 67) Who defends against an Invasion by `invaders`: the members of the group `defenders`, or - for LOCKER_ROOM (or "") - your
## top stars: champions first, then the most popular, healthy, not in the invading group and with room for another storyline, as many as
## the invaders (INVASION_DEFENDERS_MIN to INVASION_DEFENDERS_MAX).
## (Phase 87) Only defenders the invaders can be booked against (_invasion_gender_ok): a women's champion picked to defend against an
## all-male stable under a Never policy (or an unwilling worker) meant the feud's matches could never be booked.
static func get_invasion_defenders(invaders: String, defenders: String) -> Array[String]:
	var found: Array[String] = []
	var invading: Array = get_war_members(invaders, "")[0]
	if defenders != "" and defenders != LOCKER_ROOM:
		for member in get_war_members(defenders, "")[0]:
			if _invasion_gender_ok(invading, String(member)):
				found.append(String(member))
		return found
	# (As many as the invaders, within the limits - and never so many that the storyline outgrows WAR_MAX_WRESTLERS.)
	var wanted: int = mini(clampi(invading.size(), INVASION_DEFENDERS_MIN, INVASION_DEFENDERS_MAX), WAR_MAX_WRESTLERS - invading.size())
	var pool: Array[Wrestler] = []
	for w in GameState.roster:
		if invading.has(w.wrestler_name) or w.is_injured or get_for_wrestler(w.wrestler_name).size() >= MAX_PER_WRESTLER:
			continue
		if not _invasion_gender_ok(invading, w.wrestler_name):
			continue
		pool.append(w)
	pool.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
		var a_champ: bool = Contracts.is_champion(a)
		var b_champ: bool = Contracts.is_champion(b)
		if a_champ != b_champ:
			return a_champ
		return a.popularity > b.popularity)
	for w in pool.slice(0, wanted):
		found.append(w.wrestler_name)
	return found


## (Phase 87) Can this defender face the invaders as far as gender goes? Yes if the promotion's intergender policy and everyone's
## boundaries allow a mixed bout (check_intergender_pair); otherwise only if they are of the invaders' majority gender, so the Showdown
## (WAR_PAYOFF_PER_SIDE a side) can always be booked men against men or women against women.
static func _invasion_gender_ok(invading: Array, defender: String) -> bool:
	var everyone: Array = invading.duplicate()
	everyone.append(defender)
	if check_intergender_pair(everyone) == "":
		return true
	var women: int = 0
	for invader in invading:
		if Divisions.get_gender_of(String(invader)) == "Female":
			women += 1
	var majority: String = "Female" if women * 2 > invading.size() else "Male"
	return Divisions.get_gender_of(defender) == majority

## (Phase 67) "" if `participants` ([the invading group, the defending group or LOCKER_ROOM]) could start an Invasion, or why not.
static func _check_invasion(participants: Array[String]) -> String:
	if participants.size() != 2 or participants[0] == "":
		return "Pick the invading group."
	if participants[0] == participants[1]:
		return "A group can't invade itself."
	var invaders: Array = get_war_members(participants[0], "")[0]
	if invaders.is_empty():
		return "The invading group needs members on your roster."
	var defenders: Array[String] = get_invasion_defenders(participants[0], participants[1])
	if defenders.is_empty():
		return "Nobody is left to defend the promotion."
	for story in get_active():
		if story.kind == INVASION and story.groups.has(participants[0]):
			return "%s is already invading." % participants[0]
	return _check_sides(invaders, defenders)


## (Phase 67) "" if `participants` ([a stable's name, the challenger]) could start a Mutiny, or why not: a Stable with a leader on your roster
## and at least three members, the challenger one of them and not the leader, no mutiny in it already.
static func _check_mutiny(participants: Array[String]) -> String:
	if participants.size() != 2:
		return "Pick the stable and the member who challenges its leader."
	var faction: Faction = Factions.find_by_name(participants[0])
	if faction == null or faction.kind != "Stable":
		return "A mutiny happens inside a stable."
	if faction.leader == "" or GameState.get_wrestler_by_name(faction.leader) == null:
		return "%s has no leader to overthrow." % faction.faction_name
	if not faction.members.has(participants[1]):
		return "Pick one of the stable's members to lead the mutiny."
	if participants[1] == faction.leader:
		return "The leader can't mutiny against themselves."
	for story in get_active():
		if story.kind == MUTINY and story.groups.has(faction.faction_name):
			return "%s is already in the middle of a mutiny." % faction.faction_name
	var members: Array = get_war_members(faction.faction_name, "")[0]
	var others: Array = members.duplicate()
	others.erase(participants[1])
	return _check_sides([participants[1]], others)


## (Phase 86) "" if `participants` ([a stable's name, the infiltrator]) could start a Mole, or why not: one of get_mole_targets, and a face
## from outside it, with no mole in that stable already.
static func _check_mole(participants: Array[String]) -> String:
	if participants.size() != 2 or participants[0] == "" or participants[1] == "":
		return "Pick the stable and the wrestler who infiltrates it."
	var faction: Faction = Factions.find_by_name(participants[0])
	if faction == null or not get_mole_targets().has(faction):
		return "The target has to be a heel stable of %d or more." % MOLE_MIN_STABLE
	var mole: Wrestler = GameState.get_wrestler_by_name(participants[1])
	if mole == null:
		return "%s isn't on your roster." % participants[1]
	if faction.members.has(participants[1]):
		return "%s is already in %s." % [participants[1], participants[0]]
	if mole.disposition != "Face":
		return "The infiltrator has to be a face."
	for story in get_active():
		if story.kind == MOLE and story.groups.has(participants[0]):
			return "%s already has a mole in it." % participants[0]
	return _check_sides([participants[1]], get_war_members(participants[0], "")[0])


## (Phase 86) "" if these two groups ([the authority, the rebels]) could start a Corporate Mandate: a war's checks, the authority mostly
## heels and the rebels mostly faces, and no mandate between them already.
static func _check_corporate(groups: Array[String]) -> String:
	if groups.size() != 2 or groups[0] == groups[1]:
		return "Pick two different groups: the authority and the rebels."
	var members: Array = get_war_members(groups[0], groups[1])
	if (members[0] as Array).is_empty() or (members[1] as Array).is_empty():
		return "Both groups need members on your roster."
	if get_group_alignment(members[0]) != "Heel":
		return "The authority (%s) has to be a mostly heel group." % groups[0]
	if get_group_alignment(members[1]) != "Face":
		return "The rebels (%s) have to be a mostly face group." % groups[1]
	var problem: String = _check_sides(members[0], members[1])
	if problem != "":
		return problem
	for story in get_active():
		if story.kind == CORPORATE and story.groups.has(groups[0]) and story.groups.has(groups[1]):
			return "%s and %s are already fighting over a mandate." % [groups[0], groups[1]]
	return ""


## Starts a storyline (call check_can_start first). Returns it. For a CROSS_PROMO storyline `title_name` names the targeted rival
## (kept in Storyline.rival_name). For a FACTION_WAR, `participants` are the two groups' names: their members become the participants.
static func start(kind: String, participants: Array[String], title_name: String = "", story_name: String = "") -> Storyline:
	var story := Storyline.new()
	story.kind = kind
	story.participants = participants.duplicate()
	if kind == FACTION_WAR or kind == CORPORATE:
		var members: Array = get_war_members(participants[0], participants[1])
		story.groups = participants.duplicate()
		story.participants = []
		for member in members[0]:
			story.participants.append(member)
		story.split = story.participants.size()
		for member in members[1]:
			story.participants.append(member)
	elif kind == INVASION:
		# (Phase 67) The invaders first, then the defenders (a group's members, or the top stars picked now).
		var defender_label: String = participants[1] if participants[1] != "" else LOCKER_ROOM
		story.groups = [participants[0], defender_label] as Array[String]
		story.participants = []
		for member in get_war_members(participants[0], "")[0]:
			story.participants.append(member)
		story.split = story.participants.size()
		for member in get_invasion_defenders(participants[0], defender_label):
			story.participants.append(member)
	elif kind == MUTINY:
		# (Phase 67) The challenger alone on the first side for now; the leader at participants[split]; the rest pick sides later.
		var faction: Faction = Factions.find_by_name(participants[0])
		story.groups = [participants[0]] as Array[String]
		story.participants = [participants[1], faction.leader] as Array[String]
		for member in get_war_members(participants[0], "")[0]:
			if not story.participants.has(member):
				story.participants.append(member)
		story.split = 1
		var challenger: Wrestler = GameState.get_wrestler_by_name(participants[1])
		var leader: Wrestler = GameState.get_wrestler_by_name(faction.leader)
		if challenger != null and leader != null:
			Relationships.change(challenger, leader, -10, "a power struggle in %s" % faction.faction_name)
	elif kind == MOLE:
		# (Phase 86) The infiltrator alone on the first side; the stable's members on the second. They join the stable for real if they can
		# (Factions.add_member's rules); either way the storyline has them working with it until the Reveal.
		story.groups = [participants[1], participants[0]] as Array[String]
		story.participants = [participants[1]] as Array[String]
		for member in get_war_members(participants[0], "")[0]:
			story.participants.append(member)
		story.split = 1
		var stable: Faction = Factions.find_by_name(participants[0])
		if stable != null:
			Factions.add_member(stable, participants[1])
	if kind == CROSS_PROMO:
		story.rival_name = title_name
	else:
		story.title_name = title_name
	story.storyline_name = story_name if story_name.strip_edges() != "" else default_name(kind, participants, title_name)
	story.heat = START_HEAT
	story.start_total_days = GameState.get_total_days_elapsed()
	story.last_beat_day = story.start_total_days
	_note(story, "Storyline started: %s." % KINDS[kind]["stages"][0]["name"], true)
	GameState.storylines.append(story)
	return story


# --- Writers' pitches -------------------------------------------------------------------

## Ideas the creative team has come up with this week: [{"kind", "participants",
## "title_name", "name", "reason"}]. Writers bring 1-4 (by strength) and a Head Booker
## one more (Staff.get_extra_weekly_pitches); none with neither. The same ideas show
## all week (the week number seeds the randomness), and each is checked to be
## startable right now.
static func get_pitches() -> Array[Dictionary]:
	var pitches: Array[Dictionary] = []
	if GameState.roster.size() < 2:
		return pitches
	var count: int = Staff.get_extra_weekly_pitches()
	if not Staff.get_members("Writer").is_empty():
		count += 1 + int(round(3.0 * Staff.get_strength("Writer")))
	if count <= 0:
		return pitches

	var rng := RandomNumberGenerator.new()
	rng.seed = floori(GameState.get_total_days_elapsed() / 7.0) * 7919 + 13

	# (Phase 86: the four newer angles too - each pitched only when the roster fits it, see _make_pitch.)
	var kinds: Array[String] = ["Feud", "Title Chase", "Betrayal", "Push", CROSS_PROMO, MENTOR, COEXIST, MOLE, CORPORATE]
	# Shuffle deterministically with the seeded rng.
	for i in range(kinds.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap_kind: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = swap_kind

	var attempts: int = 0
	while pitches.size() < count and attempts < maxi(12, count * 3):
		var kind: String = kinds[attempts % kinds.size()]
		attempts += 1
		var idea: Dictionary = _make_pitch(kind, rng)
		if idea.is_empty():
			continue
		var duplicate: bool = false
		for existing in pitches:
			if existing["name"] == idea["name"]:
				duplicate = true
		if not duplicate:
			pitches.append(idea)
	return pitches


static func _make_pitch(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var healthy: Array[Wrestler] = []
	for w in GameState.roster:
		if not w.is_injured:
			healthy.append(w)
	if healthy.size() < 2:
		return {}

	var participants: Array[String] = []
	var title_name: String = ""
	var reason: String = ""

	match kind:
		"Feud":
			for i in range(30):
				var a: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				var b: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				if a == b:
					continue
				var opposite: bool = a.disposition != b.disposition and a.disposition != "Tweener" and b.disposition != "Tweener"
				if not opposite or absf(_standing(a) - _standing(b)) > 25.0:
					continue
				participants = [a.wrestler_name, b.wrestler_name]
				reason = "A %s and a %s of similar stature - a natural rivalry." % [a.disposition.to_lower(), b.disposition.to_lower()]
				break
		"Title Chase":
			var titles: Array[Title] = []
			for title in GameState.titles:
				if title.is_active and not title.is_vacant and not title.is_team_title() and title.holder_names.size() == 1:
					titles.append(title)
			if titles.is_empty():
				return {}
			var chosen: Title = titles[rng.randi_range(0, titles.size() - 1)]
			var challenger: Wrestler = null
			for w in healthy:
				if chosen.holder_names.has(w.wrestler_name) or not Divisions.can_hold(w, chosen):
					continue
				if challenger == null or w.popularity > challenger.popularity:
					challenger = w
			if challenger == null:
				return {}
			participants = [challenger.wrestler_name, chosen.holder_names[0]]
			title_name = chosen.title_name
			reason = "%s is the most popular non-champion around - the fans want to see them chase the %s." % [challenger.wrestler_name, chosen.title_name]
		"Betrayal":
			var betrayer: Wrestler = null
			for w in healthy:
				if w.disposition == "Face" and (betrayer == null or w.morale < betrayer.morale):
					betrayer = w
			if betrayer == null:
				return {}
			var victim: Wrestler = null
			for w in healthy:
				if w != betrayer and w.disposition == "Face" and w.popularity >= betrayer.popularity:
					if victim == null or rng.randf() < 0.5:
						victim = w
			if victim == null:
				return {}
			participants = [betrayer.wrestler_name, victim.wrestler_name]
			reason = "%s has been unhappy backstage - a turn on the more popular %s would land." % [betrayer.wrestler_name, victim.wrestler_name]
		"Push":
			var candidates: Array[Wrestler] = []
			for w in healthy:
				if w.age < 30 and w.potential_rating - w.get_overall_rating() >= 6.0 and w.popularity < 55:
					candidates.append(w)
			if candidates.is_empty():
				return {}
			var pick: Wrestler = candidates[rng.randi_range(0, candidates.size() - 1)]
			participants = [pick.wrestler_name]
			reason = "%s is young, talented and under-used - the writers think they can be a star." % pick.wrestler_name
		CROSS_PROMO:
			# The rival that has beaten you most in the ratings (else the biggest), led against by your most popular wrestler.
			var target: Rival = null
			for rival in Rivals.get_active():
				if target == null or rival.wins_vs_you > target.wins_vs_you or (rival.wins_vs_you == target.wins_vs_you and rival.fan_base > target.fan_base):
					target = rival
			if target == null:
				return {}
			var leader: Wrestler = null
			for w in healthy:
				if leader == null or w.popularity > leader.popularity:
					leader = w
			participants = [leader.wrestler_name]
			title_name = target.rival_name
			reason = "%s is the promotion everyone compares you to. An invasion angle led by %s would get people talking - and watching." % [target.rival_name, leader.wrestler_name]
		# (Phase 86) A veteran and a young prospect with a big gap between them.
		MENTOR:
			for i in range(30):
				var young: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				var veteran: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				if young == veteran or young.age >= 28 or veteran.age < MENTOR_MIN_AGE or check_mentor_pair(young, veteran) != "":
					continue
				participants = [young.wrestler_name, veteran.wrestler_name]
				reason = "%s is %d and learning fast; %s has seen it all. Pair them - and wait for the student to want more." % [young.wrestler_name, young.age, veteran.wrestler_name]
				break
		# (Phase 86) Two wrestlers who dislike each other, of similar standing, neither in a tag team.
		COEXIST:
			for i in range(30):
				var a: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				var b: Wrestler = healthy[rng.randi_range(0, healthy.size() - 1)]
				if a == b or a.tag_team_name != "" or b.tag_team_name != "" or absf(_standing(a) - _standing(b)) > 20.0:
					continue
				if Relationships.get_bond(a, b.wrestler_name) >= 0:
					continue
				participants = [a.wrestler_name, b.wrestler_name]
				reason = "%s and %s can't stand each other. Force them to team and watch it fall apart." % [a.wrestler_name, b.wrestler_name]
				break
		# (Phase 86) The biggest heel stable, infiltrated by a popular face outside it.
		MOLE:
			var targets: Array[Faction] = get_mole_targets()
			if targets.is_empty():
				return {}
			var stable: Faction = targets[rng.randi_range(0, targets.size() - 1)]
			var spy: Wrestler = null
			for w in healthy:
				if w.disposition == "Face" and not stable.members.has(w.wrestler_name) and (spy == null or w.popularity > spy.popularity):
					spy = w
			if spy == null:
				return {}
			participants = [stable.faction_name, spy.wrestler_name]
			reason = "%s run roughshod over everyone. What if %s joined them - and was working against them all along?" % [stable.faction_name, spy.wrestler_name]
		# (Phase 86) A heel group and a face group who could fight over who runs the place.
		CORPORATE:
			var heel_groups: Array[String] = []
			var face_groups: Array[String] = []
			for faction in GameState.factions:
				var alignment: String = get_group_alignment(get_war_members(faction.faction_name, "")[0])
				if alignment == "Heel":
					heel_groups.append(faction.faction_name)
				elif alignment == "Face":
					face_groups.append(faction.faction_name)
			if heel_groups.is_empty() or face_groups.is_empty():
				return {}
			participants = [heel_groups[rng.randi_range(0, heel_groups.size() - 1)], face_groups[rng.randi_range(0, face_groups.size() - 1)]]
			reason = "Make %s the office's enforcers and let %s lead the locker room's rebellion." % [participants[0], participants[1]]

	if participants.is_empty():
		return {}
	if check_can_start(kind, participants, title_name) != "":
		return {}
	return {
		"kind": kind, "participants": participants, "title_name": title_name,
		"name": default_name(kind, participants, title_name), "reason": reason,
	}


static func _standing(w: Wrestler) -> float:
	return w.get_overall_rating() * 0.5 + w.popularity * 0.3 + w.star_power * 0.2


# --- Segments ---------------------------------------------------------------------------

## The segment kinds that make sense for this storyline right now.
static func get_available_segment_kinds(story: Storyline) -> Array[String]:
	var kinds: Array[String] = ["Promo", "Interview"]
	# (Phase 62: a Triangle or a Faction War can have them too - everyone in the storyline takes part.)
	if story.participants.size() >= 2:
		kinds.append("Confrontation")
		kinds.append("Ambush")
		if can_turn_now(story):
			kinds.append("Turn")
	if story.kind == MYSTERY and bool(get_stage(story).get("reveal", false)):
		kinds.append("Reveal")
	# A war with another promotion: the segment its stage needs (a Press Conference, then Raids).
	if story.kind == CROSS_PROMO and get_stage(story).has("segment"):
		kinds.append(String(get_stage(story)["segment"]))
	# (Phase 67) A group storyline: a whole side on the mic.
	if GROUP_KINDS.has(story.kind):
		kinds.append("Group Promo")
	return kinds


## Can a Turn segment be booked for this storyline now: a Betrayal at The Turn, or (phase 86) a "turn_ok" stage (a Mentor's Shadow's
## Parting of Ways, a Co-Exist's Snapping Point) - once only.
static func can_turn_now(story: Storyline) -> bool:
	if story == null or story.turned:
		return false
	var stage: Dictionary = get_stage(story)
	return (story.kind == "Betrayal" and bool(stage.get("turn", false))) or bool(stage.get("turn_ok", false))


## Who takes part in a segment of this kind. For one-person kinds `lead` is who
## speaks; two-person kinds use both participants (participants[0] first). (Phase 67) A Group Promo is the lead and everyone on their
## side of a group storyline; a confrontation or an ambush in one is everyone on both sides.
static func get_segment_people(story: Storyline, kind: String, lead: String) -> Array[String]:
	if bool(SEGMENT_KINDS[kind].get("group", false)) and GROUP_KINDS.has(story.kind):
		var index: int = story.participants.find(lead)
		var side: Array[String] = get_side_members(story, 0 if index >= 0 and index < story.split else 1)
		if index < 0:
			side = get_side_members(story, 0)
			lead = side[0] if not side.is_empty() else lead
		side.erase(lead)
		side.push_front(lead)
		return side
	if int(SEGMENT_KINDS[kind]["people"]) == 1:
		return [lead] as Array[String]
	return story.participants.duplicate()


## (Phase 87) A group storyline's brawl (an Ambush, a Confrontation - everyone on both sides, see get_segment_people) goes ahead without
## whoever can't make it (injured, booked elsewhere on the card, off the brand...), as long as more than half of `people` can and both sides
## are still in it. It used to need every member, so one absent invader stalled an Invasion's Arrival for good (the three-year stress test's
## 0% Invasion completions). `available` is a Callable(name: String) -> bool. Returns who takes part, or [] if too few (or not a group
## storyline).
static func get_group_segment_quorum(story: Storyline, people: Array[String], available: Callable) -> Array[String]:
	var found: Array[String] = []
	if story == null or not GROUP_KINDS.has(story.kind) or people.size() < 2:
		return found
	var sides_seen: Array[int] = []
	for person in people:
		if not bool(available.call(person)):
			continue
		found.append(person)
		var side: int = 0 if story.participants.find(person) < story.split else 1
		if not sides_seen.has(side):
			sides_seen.append(side)
	if found.size() * 2 <= people.size() or sides_seen.size() < 2:
		found.clear()
	return found


## How good a segment would be - the same 0-100 blend that gets converted to
## stars: the participants' ability in what the segment tests, a little of how
## over they are, a Writer's (and, for promos and interviews, an Interviewer's)
## help, chemistry for face-vs-heel, and a random good-night/bad-night swing that
## is narrower for steady performers.
static func rate_segment(kind: String, wrestlers: Array[Wrestler], interviewer: StaffMember = null) -> float:
	var forecast: Dictionary = forecast_segment(kind, wrestlers, interviewer)
	var value: float = float(forecast["value"]) + randf_range(-float(forecast["swing"]), float(forecast["swing"]))
	return MatchEngine._to_quarter_stars(clampf(value, 0.0, 100.0))


## (Phase 91) The predictable part of rate_segment, for the Segment Builder's "How it will land": {"value" (0-100 before the night's
## swing), "swing" (how far either way the night can take it), "skills" ({name: that wrestler's 0-100 in what this kind tests}),
## "chemistry" (the face-vs-heel points for two people), "staff" (a Writer's / Interviewer's points)}. rate_segment adds the swing.
static func forecast_segment(kind: String, wrestlers: Array[Wrestler], interviewer: StaffMember = null) -> Dictionary:
	var info: Dictionary = SEGMENT_KINDS[kind]
	var skill_total: float = 0.0
	var popularity_total: float = 0.0
	var consistency_total: float = 0.0
	var skills: Dictionary = {}
	for w in wrestlers:
		var skill: float = 0.0
		for stat in info["stats"]:
			skill += float(w.get(stat)) * float(info["stats"][stat])
		skills[w.wrestler_name] = skill
		skill_total += skill
		popularity_total += w.popularity
		consistency_total += MatchEngine._get_consistency(w)
	var count: float = maxf(float(wrestlers.size()), 1.0)
	var value: float = skill_total / count * 0.8 + popularity_total / count * 0.2
	var chemistry: float = 0.0
	if wrestlers.size() == 2:
		chemistry = MatchEngine._get_disposition_bonus(wrestlers[0], wrestlers[1]) * 0.8
		value += chemistry
	var staff_bonus: float = Staff.get_segment_bonus(kind, interviewer)
	value += staff_bonus
	var swing: float = 14.0 - 8.0 * (consistency_total / count / 100.0)
	return {"value": value, "swing": swing, "skills": skills, "chemistry": chemistry, "staff": staff_bonus}


## A post-match angle (see Angles) has just built heat between the people in a storyline: counts as one of its segments. Returns lines to show under the angle.
static func register_angle(story: Storyline, stars: float, kind: String) -> Array[String]:
	story.total_segments += 1
	return _register_beat(story, "segment", stars, kind, "")


## Runs one booked segment from a show card (a dictionary {"storyline": name,
## "kind": String, "wrestlers": Array, "result": ""}). Fills in its "result" text
## and returns {"ran": bool, "stars": float, "wrestlers": Array[Wrestler]}.
static func run_segment(segment: Dictionary) -> Dictionary:
	var kind: String = segment["kind"]
	# A STANDALONE segment ("storyline" is "") belongs to no storyline: it fills the show and puts people over,
	# but builds no heat.
	var standalone: bool = String(segment["storyline"]) == ""
	var story: Storyline = null if standalone else find_by_name(segment["storyline"])
	var wrestlers: Array[Wrestler] = []
	# (Phase 87) A group storyline's brawl runs without the members who can't take part tonight, if most of them can
	# (get_group_segment_quorum) - instead of the whole segment being cancelled.
	if story != null and SEGMENT_KINDS.has(kind) and int(SEGMENT_KINDS[kind]["people"]) != 1:
		var booked: Array[String] = []
		for wrestler_name in segment["wrestlers"]:
			booked.append(String(wrestler_name))
		var talking: bool = CardFlow.TALKING_SEGMENTS.has(kind)
		var quorum: Array[String] = get_group_segment_quorum(story, booked, func(person: String) -> bool:
			var member: Wrestler = GameState.get_wrestler_by_name(person)
			if member == null or Alignment.is_repackaging(member) or Resistance.is_walked_out(member):
				return false
			return talking or not (member.is_injured or is_written_off(member)))
		if not quorum.is_empty() and quorum.size() < booked.size():
			segment["wrestlers"] = quorum
	for wrestler_name in segment["wrestlers"]:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w == null:
			segment["result"] = "Segment cancelled - %s left the promotion." % wrestler_name
			return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
		if Alignment.is_repackaging(w):
			segment["result"] = "Segment cancelled - %s is being repackaged." % wrestler_name
			return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
		if Resistance.is_walked_out(w):
			segment["result"] = "Segment cancelled - %s has walked out." % wrestler_name
			return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
		wrestlers.append(w)
	if not standalone and (story == null or not story.is_active()):
		segment["result"] = "Segment cancelled - the storyline is over."
		return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	# Physical segments need healthy wrestlers (anyone can talk).
	if not CardFlow.TALKING_SEGMENTS.has(kind):
		for w in wrestlers:
			if w.is_injured:
				segment["result"] = "Segment cancelled - %s is injured." % w.wrestler_name
				return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
			# (Phase 76) ...and nobody written off TV by an Injury Angle (they can still talk).
			if is_written_off(w):
				segment["result"] = "Segment cancelled - %s is written off TV." % w.wrestler_name
				return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	if kind == "Turn" and (standalone or not can_turn_now(story)):
		segment["result"] = "Segment cancelled - the storyline isn't at the turn."
		return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	if kind == "Reveal" and (standalone or story.kind != MYSTERY or not bool(get_stage(story).get("reveal", false))):
		segment["result"] = "Segment cancelled - the storyline isn't at the reveal."
		return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	if bool(SEGMENT_KINDS[kind].get("crosspromo", false)) and (standalone or story.kind != CROSS_PROMO):
		segment["result"] = "Segment cancelled - there's no war with another promotion to take it to."
		return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	# An interview is run by the Interviewer it was booked with (see check_can_book_segment): if they have gone, it can't be.
	var interviewer: StaffMember = null
	if kind == "Interview" and String(segment.get("interviewer", "")) != "":
		interviewer = Staff.find_interviewer(String(segment["interviewer"]))
		if interviewer == null:
			segment["result"] = "Segment cancelled - %s is no longer with the promotion to run the interview." % segment["interviewer"]
			return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}

	var stars: float = rate_segment(kind, wrestlers, interviewer)

	# Being on the show counts as being used; a good segment helps everyone in it.
	var today: int = GameState.get_total_days_elapsed()
	for w in wrestlers:
		w.last_match_day = today
		w.popularity = clampi(int(round(w.popularity + (stars - 2.5) * 1.0)), 0, 100)
		if stars >= 3.5:
			w.morale = clampi(w.morale + 1, 0, 100)

	var lines: Array[String] = ["%s: %s" % [kind, MatchEngine.format_star_rating(stars)]]
	if interviewer != null:
		lines[0] += "   (interviewer: %s)" % interviewer.staff_name
	if bool(SEGMENT_KINDS[kind].get("group", false)) and (standalone or not GROUP_KINDS.has(story.kind)):
		segment["result"] = "Segment cancelled - a group promo needs a stable storyline."
		return {"ran": false, "stars": 0.0, "wrestlers": wrestlers}
	if not standalone:
		story.total_segments += 1
		lines.append_array(_register_beat(story, "segment", stars, kind, ""))
		# (Phase 67) A group promo fires its whole side up - or, done badly, costs them.
		if kind == "Group Promo" and not wrestlers.is_empty():
			var swing: int = GROUP_SWING if stars >= 3.5 else (-GROUP_SWING if stars < 2.0 else 0)
			if swing != 0:
				for w in wrestlers:
					w.momentum = clampi(w.momentum + swing, -50, 50)
				lines.append("War: %s - momentum %+d each." % [get_war_group(story, wrestlers[0].wrestler_name), swing])
	# What the promo or interview was FOR.
	lines.append_array(apply_intent(segment, wrestlers, stars))
	segment["result"] = "\n".join(lines)
	return {"ran": true, "stars": stars, "wrestlers": wrestlers}


# --- Intents ----------------------------------------------------------------------------------------

## "" if this segment could be booked, or why not: an Interview needs an employed Interviewer, and an intent needs a Promo or an Interview and whatever it is aimed at.
## `speaker` is the wrestler's real name.
static func check_can_book_segment(kind: String, speaker: String, intent: String, target: String, target_show: String, interviewer: String) -> String:
	if kind == "Interview":
		if Staff.get_members("Interviewer").is_empty():
			return "An interview needs an Interviewer. Hire one in Staff first."
		if Staff.find_interviewer(interviewer) == null:
			return "Pick which Interviewer runs the interview."
	if intent == "" or intent == INTENT_NONE:
		return ""
	if not INTENTS.has(intent):
		return "Pick what the %s is for." % kind.to_lower()
	if not TALKING_KINDS.has(kind):
		return "Only a promo or an interview can have an aim."
	var needs: String = String(INTENTS[intent]["needs"])
	if needs == "wrestler":
		if target == "" or GameState.get_wrestler_by_name(target) == null:
			return "Pick who it is aimed at."
		if target == speaker:
			return "They can't aim it at themselves."
	elif needs == "match":
		if find_buildable_match(speaker, target, target_show).is_empty():
			return "Pick an upcoming match to build (one booked on a coming show that they are in)."
	return ""


## Matches booked on shows still to come that this wrestler is in, and that a promo could build: [{"show": Show, "match": Dictionary, "opponent": String, "label": String}].
## A dark match or one that has already been run doesn't count.
static func get_buildable_matches(speaker: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var today: int = GameState.get_total_days_elapsed()
	for show in GameState.events:
		if show.is_completed or show.is_cancelled or show.scheduled_total_days < today:
			continue
		for match_data in show.matches:
			if String(match_data["result"]) != "" or CardFlow.is_dark(match_data):
				continue
			var names: Array[String] = MatchTypes.get_participants(match_data)
			if not names.has(speaker):
				continue
			var others: Array[String] = []
			for other_name in names:
				if other_name != speaker:
					others.append(Personas.display(other_name))
			found.append({
				"show": show, "match": match_data, "opponent": _first_opponent(names, speaker),
				"label": "vs %s  -  %s (%s)" % [", ".join(others), show.show_name, show.get_scheduled_display()],
			})
	return found


static func _first_opponent(names: Array[String], speaker: String) -> String:
	for other_name in names:
		if other_name != speaker:
			return other_name
	return ""


## The still-to-be-run match on the show called `target_show` that has both `speaker` and `opponent` in it, or {}.
static func find_buildable_match(speaker: String, opponent: String, target_show: String) -> Dictionary:
	for entry in get_buildable_matches(speaker):
		if entry["show"].show_name == target_show and (opponent == "" or MatchTypes.get_participants(entry["match"]).has(opponent)):
			return entry["match"]
	return {}


## A promo or interview has just been run at `stars`: works out what its intent did and returns lines to show under it. The effects come from how well it went, never from luck
## beyond the rating itself.
static func apply_intent(segment: Dictionary, wrestlers: Array[Wrestler], stars: float) -> Array[String]:
	var lines: Array[String] = []
	var intent: String = String(segment.get("intent", ""))
	if not INTENTS.has(intent) or wrestlers.is_empty():
		return lines
	var speaker: Wrestler = wrestlers[0]
	var target_name: String = String(segment.get("target", ""))
	var target: Wrestler = GameState.get_wrestler_by_name(target_name)
	var who: String = speaker.get_display_name()
	match intent:
		"Hype Self":
			var gain: int = clampi(int(round((stars - 2.0) * 2.0)), -3, 6)
			speaker.momentum = clampi(speaker.momentum + gain, -50, 50)
			if stars >= 3.5:
				speaker.popularity = clampi(speaker.popularity + 1, 0, 100)
			lines.append("Intent - hype: %s's momentum %+d%s." % [who, gain, " and the fans took to them" if stars >= 3.5 else (" (it fell flat)" if gain < 0 else "")])
		"Put Opponent Over":
			if target == null:
				lines.append("Intent - put over: %s is no longer around to be put over." % target_name)
			else:
				var pop_gain: int = clampi(int(round(stars * 1.5)), 0, 8)
				target.popularity = clampi(target.popularity + pop_gain, 0, 100)
				target.momentum = clampi(target.momentum + clampi(int(round(stars)), 1, 4), -50, 50)
				var cost: int = clampi(int(round(stars)), 1, 4)
				var selfless: bool = Resistance.get_attitude(speaker) == Resistance.SELFLESS
				if selfless:
					cost = maxi(cost - 2, 0)
					speaker.morale = clampi(speaker.morale + 1, 0, 100)
				speaker.momentum = clampi(speaker.momentum - cost, -50, 50)
				lines.append("Intent - put over: %s's popularity +%d; %s's momentum -%d%s." % [target.get_display_name(), pop_gain, who, cost, " (a team player doesn't mind)" if selfless else ""])
		"Build Upcoming Match":
			var built: Dictionary = find_buildable_match(speaker.wrestler_name, target_name, String(segment.get("target_show", "")))
			if built.is_empty():
				lines.append("Intent - build: the match this was meant to sell is no longer booked, so nothing was built.")
			else:
				var hype: float = minf(float(built.get("hype", 0.0)) + stars * HYPE_PER_STAR, MAX_HYPE)
				built["hype"] = hype
				var line: String = "Intent - build: the match with %s on %s is sold (crowd +%.2f stars when it runs)" % [Personas.display(target_name), segment.get("target_show", ""), hype]
				for story in find_related_sides(built["sides"]):
					var heat_gain: int = maxi(int(round((stars - 2.0) * 3.0)), 0)
					story.heat = clampi(story.heat + heat_gain, 0, 100)
					story.last_beat_day = GameState.get_total_days_elapsed()
					story.went_cold_noted = false
					line += "; %s heat +%d" % [story.storyline_name, heat_gain]
				lines.append(line + ".")
		"Call Out Talent":
			lines.append(_call_out(speaker, target, target_name, stars))
	return lines


## A call-out: a good one starts something (a Title Chase against a champion, or a Feud), and feeds a storyline the two already share.
static func _call_out(speaker: Wrestler, target: Wrestler, target_name: String, stars: float) -> String:
	if target == null:
		return "Intent - call out: %s is no longer around to answer." % target_name
	var who: String = speaker.get_display_name()
	var rival: String = target.get_display_name()
	if stars < CALL_OUT_MIN_STARS:
		return "Intent - call out: %s's challenge to %s fell flat; nobody took the bait." % [who, rival]
	var heat_gain: int = int(round((stars - 2.0) * 4.0))
	var shared: Array[Storyline] = find_related(speaker.wrestler_name, target.wrestler_name)
	if not shared.is_empty():
		shared[0].heat = clampi(shared[0].heat + heat_gain, 0, 100)
		shared[0].last_beat_day = GameState.get_total_days_elapsed()
		return "Intent - call out: %s's challenge fed %s (heat +%d)." % [who, shared[0].storyline_name, heat_gain]
	var pair: Array[String] = [speaker.wrestler_name, target.wrestler_name]
	var held: Title = _find_held_singles_title(target.wrestler_name)
	if held != null and check_can_start("Title Chase", pair, held.title_name) == "":
		var chase: Storyline = start("Title Chase", pair, held.title_name)
		chase.heat = clampi(chase.heat + heat_gain, 0, 100)
		return "Intent - call out: %s called out champion %s for the %s: a Title Chase begins." % [who, rival, held.title_name]
	var problem: String = check_can_start("Feud", pair)
	if problem == "":
		var feud: Storyline = start("Feud", pair)
		feud.heat = clampi(feud.heat + heat_gain, 0, 100)
		return "Intent - call out: %s called out %s: a Feud begins (%s)." % [who, rival, feud.storyline_name]
	return "Intent - call out: %s called out %s, but no storyline could be started (%s)" % [who, rival, problem]


## The singles title this wrestler is the sole holder of, or null.
static func _find_held_singles_title(holder_name: String) -> Title:
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and not title.is_team_title() and title.holder_names.size() == 1 and title.holder_names[0] == holder_name:
			return title
	return null


# --- Matches --------------------------------------------------------------------------------

## A match has just been run (after MatchEngine.book_match). Feeds every storyline
## it relates to. `overall` is the match's 0-5 star rating, `title_name` the belt
## if it was a title match. Returns lines to show under the match result.
static func record_match(name_a: String, name_b: String, winner_name: String, overall: float, title_name: String) -> Array[String]:
	return record_match_sides([[name_a], [name_b]], 0 if winner_name == name_a else 1, overall, title_name)


## The same for any match: `sides` are arrays of wrestler names and `winner_side`
## the index of the winning one. `is_draw`: a Time-Limit Draw - there is no winner, so it can feed a storyline's heat but never pay it off (see _register_beat).
## `format_name` (phase 67, "" = unknown): the match type - a group war's payoff fought as a WAR_PAYOFF_FORMATS spectacle earns extra heat.
static func record_match_sides(sides: Array, winner_side: int, overall: float, title_name: String, stipulation: String = "", is_draw: bool = false, format_name: String = "", finish_name: String = "", involved: String = "") -> Array[String]:
	var notes: Array[String] = []
	var winning_names: Array = [] if is_draw else sides[winner_side]
	# (Phase 78) A distraction, a backfired interference or a commentary provocation intensifies the feud behind it: every storyline the match
	# feeds - and any between whoever caused it (`involved`) and someone in the ring - gains DIRTY_FINISH_HEAT_MIN-MAX heat.
	if not is_draw and MatchTypes.FEUD_FINISHES.has(finish_name):
		var bitter: Array[Storyline] = find_related_sides(sides)
		if involved != "":
			for story in get_for_wrestler(involved):
				for side in sides:
					for person in side:
						if person != involved and story.participants.has(person) and not bitter.has(story):
							bitter.append(story)
		for story in bitter:
			if STREAK_KINDS.has(story.kind):
				continue
			var extra: int = randi_range(DIRTY_FINISH_HEAT_MIN, DIRTY_FINISH_HEAT_MAX)
			story.heat = clampi(story.heat + extra, 0, 100)
			story.last_beat_day = GameState.get_total_days_elapsed()
			notes.append("Storyline: %s - the %s made it more bitter (heat +%d)" % [story.storyline_name, finish_name.to_lower(), extra])
			_note(story, "A %s intensified it." % finish_name.to_lower(), true)
	# (Phase 111) A match thrown out mid-feud: nothing settled, everything inflamed.
	if finish_name == MatchTypes.NO_CONTEST:
		for story in find_related_sides(sides):
			if STREAK_KINDS.has(story.kind):
				continue
			var extra: int = randi_range(DIRTY_FINISH_HEAT_MIN, DIRTY_FINISH_HEAT_MAX)
			story.heat = clampi(story.heat + extra, 0, 100)
			notes.append("Storyline: %s - the no contest settled nothing and inflamed everything (heat +%d)" % [story.storyline_name, extra])
	for story in find_related_sides(sides):
		story.total_matches += 1
		# (Phase 67) A group war's payoff fought as a real spectacle - War Games, an Elimination Chamber, an elimination tag - is an event.
		if GROUP_KINDS.has(story.kind) and is_payoff_stage(story) and not is_draw and (WAR_PAYOFF_FORMATS.has(format_name) or WAR_PAYOFF_STIPS.has(stipulation)) and _payoff_ready(story, sides):
			story.heat = clampi(story.heat + WAR_SPECTACLE_HEAT, 0, 100)
			notes.append("War: %s - settled in %s (heat +%d)" % [story.storyline_name, format_name if WAR_PAYOFF_FORMATS.has(format_name) else "an elimination match", WAR_SPECTACLE_HEAT])
		# How the stipulation suits the rivalry (phase 50): a violent one at the boiling point adds heat; a grudge settled under plain rules
		# lands flatter. The beat below is then judged on `stars`.
		var stars: float = overall
		var escalation: Dictionary = _stipulation_escalation(story, stipulation, overall)
		if int(escalation["heat"]) > 0:
			story.heat = clampi(story.heat + int(escalation["heat"]), 0, 100)
			notes.append("Storyline: %s - escalation inside the %s (heat +%d)" % [story.storyline_name, stipulation, int(escalation["heat"])])
			_note(story, "The rivalry boiled over inside the %s." % stipulation, true)
			Inbox.post("Storylines", "%s boils over" % story.storyline_name,
				"The intense rivalry between %s reached a boiling point inside the %s, thrilling the audience." % [story.get_participants_text(), stipulation],
				"storyline:%s" % story.storyline_name)
		elif bool(escalation["flat"]):
			stars = maxf(overall - STANDARD_PAYOFF_PENALTY, 0.0)
			notes.append("Storyline: The crowd expected a more decisive, violent stipulation to settle this bitter blood feud.")
		# The storyline's "winner": a participant on the winning side (in a multi-man side, the first of them in the storyline's own order -
		# a Faction War then credits that wrestler's group).
		var winner_name: String = ""
		for participant in story.participants:
			if winning_names.has(participant) and winner_name == "":
				winner_name = participant
		if STREAK_KINDS.has(story.kind):
			if is_draw:
				notes.append_array(_register_push_draw(story, stars))
			else:
				notes.append_array(_register_push_match(story, winning_names.has(story.participants[0]), stars))
		else:
			var source: String = "match"
			if title_name != "":
				source = "title_match"
			# (Phase 62) Is everyone in it, each on a side of their own? (A Triangle's payoff needs all three.) (Phase 67: a group storyline's
			# payoff needs enough of both sides - see _payoff_ready.)
			var all_in: bool = _payoff_ready(story, sides) if GROUP_KINDS.has(story.kind) else _distinct_sides(story.participants, sides) >= story.participants.size()
			# (Phase 76) A Love Triangle is also settled by the challenger against the rival (the object of affection as special referee).
			if story.kind == LOVE_TRIANGLE:
				all_in = is_love_payoff(story, sides)
			# (Phase 86) A teamed storyline: a "together" stage wants them on the same side, the payoff on opposite sides (a Mole's payoff
			# also needs enough of the stable - _payoff_ready). A Corporate Mandate's Final Stand must be a spectacle.
			var was_together: bool = TEAMED_KINDS.has(story.kind) and is_together_stage(story)
			if TEAMED_KINDS.has(story.kind):
				var position: String = get_teamed_position(story, sides)
				all_in = position == "together" if was_together else (position == "apart" and (story.kind != MOLE or _payoff_ready(story, sides)))
			if story.kind == CORPORATE and bool(get_stage(story).get("spectacle", false)):
				all_in = all_in and (WAR_PAYOFF_FORMATS.has(format_name) or WAR_PAYOFF_STIPS.has(stipulation))
			if was_together and all_in and not is_draw:
				notes.append(_teamed_line(story, winning_names.has(story.participants[0])))
			var was_active: bool = story.is_active()
			notes.append_array(_register_beat(story, source, stars, "", winner_name, title_name, stipulation, is_draw, all_in))
			# (Phase 67) Every clash between the sides moves both whole sides (while it is still running - the end has its own reward).
			# (Phase 86: not while a Mole is still working with the stable - that's teamwork, not a clash.)
			if GROUP_KINDS.has(story.kind) and was_active and story.is_active() and not is_draw and not was_together:
				notes.append_array(_group_swing(story, winner_name))
	return notes


## (Phase 86) A line for a teamed storyline's people working together in a match (`won`: their side won). A Mole's "help" is sabotage:
## each match with the stable costs its chemistry GROUP_CHEMISTRY_SWING.
static func _teamed_line(story: Storyline, won: bool) -> String:
	match story.kind:
		MENTOR:
			return "Storyline: %s - %s and %s %s as a team." % [story.storyline_name, story.participants[1], story.participants[0], "won" if won else "came up short"]
		COEXIST:
			return "Storyline: %s - %s" % [story.storyline_name, "they got it done, barely" if won else "a miscommunication cost them"]
		MOLE:
			var stable: Faction = Factions.find_by_name(story.groups[1]) if story.groups.size() > 1 else null
			if stable != null:
				stable.chemistry = clampi(stable.chemistry - GROUP_CHEMISTRY_SWING, 0, 100)
			return "Storyline: %s - an 'accidental' miscommunication from %s (%s chemistry -%d)" % [story.storyline_name, story.participants[0], story.groups[1] if story.groups.size() > 1 else "the stable", GROUP_CHEMISTRY_SWING]
	return ""


## (Phase 67) A group storyline's two sides after a match the side of `winner_name` won: every member of it (not just those in the match)
## gains GROUP_SWING momentum, every member of the other loses it, and a real faction on either side gains / loses GROUP_CHEMISTRY_SWING
## chemistry. Returns a line for the match's result (none if no participant won).
static func _group_swing(story: Storyline, winner_name: String) -> Array[String]:
	var lines: Array[String] = []
	var index: int = story.participants.find(winner_name)
	if index < 0:
		return lines
	var winning_side: int = 0 if index < story.split else 1
	for side in [0, 1]:
		var delta: int = GROUP_SWING if side == winning_side else -GROUP_SWING
		for member in get_side_members(story, side):
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if w != null:
				w.momentum = clampi(w.momentum + delta, -50, 50)
		if story.kind != MUTINY and side < story.groups.size():
			var faction: Faction = Factions.find_by_name(story.groups[side])
			if faction != null:
				faction.chemistry = clampi(faction.chemistry + (GROUP_CHEMISTRY_SWING if side == winning_side else -GROUP_CHEMISTRY_SWING), 0, 100)
	var winners: String = get_war_group(story, winner_name)
	var losers: String = get_war_group(story, story.participants[story.split] if winning_side == 0 else story.participants[0])
	lines.append("War: %s gain ground (momentum +%d each); %s lose it (-%d each)." % [winners, GROUP_SWING, losers, GROUP_SWING])
	return lines


# --- Stipulation escalation (phase 50) -----------------------------------------------------------

## The stipulations that settle a grudge the way a crowd wants it settled: violent or specialty rules (not a multi-way Briefcase Ladder).
const ESCALATION_STIPS: Array[String] = [
	"No Disqualification", "Street Fight", "Hardcore", "Steel Cage", "Hell in a Cell", "Ladder", "Tables", "TLC", "Last Man Standing",
	"I Quit", "Falls Count Anywhere", "Lumberjack", "Casket", "Barbed Wire", "Inferno", "Strap", "Ambulance", "First Blood",
	"Mask vs. Hair", "Hair vs. Hair",
]
## A two-person rivalry at its boiling point: its payoff stage, or this much heat.
const ESCALATION_HEAT: int = 65
## The escalation bonus runs from ESCALATION_MIN (a 1-star match) to ESCALATION_MAX (a 5-star one).
const ESCALATION_MIN: int = 6
const ESCALATION_MAX: int = 12
## How much flatter (in stars, as the storyline judges its payoff) a grudge feud's blow-off lands under plain Standard rules.
const STANDARD_PAYOFF_PENALTY: float = 0.25
## The storylines that are a personal grudge (a Title Chase is about the belt, so a Standard title match is fine).
const GRUDGE_KINDS: Array[String] = ["Feud", "Betrayal"]


## How a match's stipulation suits this storyline: {"heat": escalation bonus (0 if none), "flat": true when a grudge feud's payoff is
## booked under plain Standard rules}. Only two-person storylines escalate; `stipulation` "" (unknown) never counts either way.
static func _stipulation_escalation(story: Storyline, stipulation: String, stars: float) -> Dictionary:
	var found: Dictionary = {"heat": 0, "flat": false}
	# (Phase 67) Group storylines escalate too - a Faction War's Escalation stage is built on it.
	if stipulation == "" or (int(KINDS[story.kind]["people"]) != 2 and not GROUP_KINDS.has(story.kind)):
		return found
	var boiling: bool = is_payoff_stage(story) or story.heat >= ESCALATION_HEAT or bool(get_stage(story).get("escalating", false))
	if boiling and ESCALATION_STIPS.has(stipulation):
		found["heat"] = get_escalation_heat(stars)
	elif stipulation == "Standard" and is_payoff_stage(story) and GRUDGE_KINDS.has(story.kind):
		found["flat"] = true
	return found


## The escalation bonus for a match rated `stars`: the better it delivered, the more it thrilled them (6 up to a 1-star match, 12 from 5).
static func get_escalation_heat(stars: float) -> int:
	return clampi(ESCALATION_MIN + int(round(maxf(stars - 1.0, 0.0) * 1.5)), ESCALATION_MIN, ESCALATION_MAX)


# --- The schedule (phase 50) -------------------------------------------------------------------------

## The next `count` shows still to run (not completed or cancelled), soonest first.
static func get_upcoming_shows(count: int = 4) -> Array[Show]:
	var today: int = GameState.get_total_days_elapsed()
	var shows: Array[Show] = []
	for show in GameState.events:
		if not show.is_completed and not show.is_cancelled and show.scheduled_total_days >= today:
			shows.append(show)
	shows.sort_custom(func(a: Show, b: Show) -> bool: return a.scheduled_total_days < b.scheduled_total_days)
	if shows.size() > count:
		shows.resize(count)
	return shows


## The active storylines a show's card feeds: a match between their participants (see find_related_sides) or a segment booked for them.
static func get_featured_on(show: Show) -> Array[Storyline]:
	var featured: Array[Storyline] = []
	for match_data in show.matches:
		for story in find_related_sides(match_data["sides"]):
			if not featured.has(story):
				featured.append(story)
	for segment in show.segments:
		var story: Storyline = find_by_name(String(segment.get("storyline", "")))
		if story != null and not featured.has(story):
			featured.append(story)
	return featured


## Days since the storyline was last fed (a beat); from a week on, its heat is fading (see weekly_update).
static func get_days_unfed(story: Storyline) -> int:
	return GameState.get_total_days_elapsed() - story.last_beat_day


static func _register_push_match(story: Storyline, won: bool, stars: float) -> Array[String]:
	story.last_beat_day = GameState.get_total_days_elapsed()
	story.went_cold_noted = false
	var notes: Array[String] = []
	if not won:
		story.heat = clampi(story.heat - 8, 0, 100)
		var lost_beats: int = story.beats_in_stage
		story.beats_in_stage = 0
		_note(story, "%s lost - the momentum is broken." % story.participants[0], false)
		notes.append("Storyline: %s - momentum broken (heat -8)" % story.storyline_name)
		if lost_beats == 0:
			notes[0] = "Storyline: %s - a loss hurts (heat -8)" % story.storyline_name
		return notes

	var delta: int = _heat_delta(stars)
	if is_payoff_stage(story):
		story.heat = clampi(story.heat + int(round(delta * 1.5)), 0, 100)
		conclude(story, story.heat, story.participants[0], ("%s is all the way back." if story.kind == REDEMPTION else "%s broke through.") % story.participants[0])
		notes.append("Storyline: %s concluded - %s!" % [story.storyline_name, story.grade])
		return notes

	story.heat = clampi(story.heat + delta, 0, 100)
	story.beats_in_stage += 1
	var line: String = "Storyline: %s - heat %+d" % [story.storyline_name, delta]
	if story.beats_in_stage >= int(get_stage(story)["beats"]):
		_advance_stage(story)
		line += " - now at %s" % get_stage(story)["name"]
	notes.append(line)
	return notes


## A Push's wrestler drew rather than won or lost: the push neither breaks (that needs an actual loss) nor advances (that needs an actual win) - just heat for the effort.
static func _register_push_draw(story: Storyline, stars: float) -> Array[String]:
	story.last_beat_day = GameState.get_total_days_elapsed()
	story.went_cold_noted = false
	var delta: int = _heat_delta(stars)
	story.heat = clampi(story.heat + delta, 0, 100)
	return ["Storyline: %s - a time-limit draw neither builds nor breaks the push (heat %+d)" % [story.storyline_name, delta]]


## One beat for a two-person storyline. source: "segment", "match" (any match
## between the participants) or "title_match". kind: the segment kind (segments
## only). `is_draw`: a Time-Limit Draw never pays off a payoff stage - the rivalry isn't settled. Returns lines describing what happened.
static func _register_beat(story: Storyline, source: String, stars: float, segment_kind: String, winner_name: String, title_name: String = "", stipulation: String = "", is_draw: bool = false, all_in: bool = true) -> Array[String]:
	var notes: Array[String] = []
	story.last_beat_day = GameState.get_total_days_elapsed()
	story.went_cold_noted = false
	var delta: int = _heat_delta(stars)
	# (Phase 109) Real heat: leads who genuinely dislike each other sell it harder (Politics.get_real_heat_factor).
	if delta > 0:
		delta = int(round(delta * (1.0 + Politics.get_real_heat_factor(story.participants))))
	var stage: Dictionary = get_stage(story)
	# (Phase 62) A Triangle fought over a title is paid off only by that title match, like a Title Chase.
	var needs_title: bool = story.kind == "Title Chase" or (story.kind == TRIANGLE and story.title_name != "")

	# Push storylines (and Redemption arcs) only advance on match wins; a promo just adds heat.
	if STREAK_KINDS.has(story.kind):
		story.heat = clampi(story.heat + delta, 0, 100)
		notes.append("Storyline: %s - heat %+d" % [story.storyline_name, delta])
		return notes

	var is_match: bool = source != "segment"
	var counts: bool = true
	var concludes: bool = false

	if bool(stage.get("payoff", false)):
		# Only a match between the participants pays it off (and a title chase
		# needs the title match itself). A Time-Limit Draw never settles it.
		if is_draw:
			counts = false
		elif not is_match:
			counts = false
		elif needs_title and title_name != story.title_name:
			counts = false
		elif stage.has("stipulation") and stipulation != String(stage["stipulation"]):
			counts = false
		elif stage.has("stipulations") and not (stage["stipulations"] as Array).has(stipulation):
			counts = false
		elif (bool(stage.get("all_in", false)) or bool(stage.get("love", false))) and not all_in:
			counts = false
		else:
			concludes = true
	elif bool(stage.get("turn", false)):
		counts = segment_kind == "Turn"
	elif bool(stage.get("together", false)) and is_match:
		# (Phase 86) Only teaming moves a "together" stage on (record_match_sides passes it in `all_in`); a match against each other adds heat.
		counts = all_in
	elif bool(stage.get("reveal", false)):
		# Only the Reveal segment pays a mystery off: a match or a promo just adds heat.
		counts = segment_kind == "Reveal"
	elif stage.has("segment"):
		# A Cross-Promotional stage moves on only with its own segment (a Press Conference, a Raid) - and the bigger the rival, the more it
		# gets people talking.
		counts = segment_kind == String(stage["segment"])
		if counts:
			delta += _rival_heat(story)
	elif stage.has("segments"):
		# (Phase 67) An Invasion's Arrival moves on only with a beatdown (an Ambush, a Post-Match Beatdown); anything else adds heat.
		counts = (stage["segments"] as Array).has(segment_kind)
	elif bool(stage.get("hijack", false)):
		# (Phase 67) The Title Hijacking needs a title match between the sides; the invaders walking out with the belt is a shock.
		counts = source == "title_match"
		if counts and winner_name != "" and story.participants.find(winner_name) < story.split:
			delta += HIJACK_HEAT
			_note(story, "%s hijacked the %s!" % [get_war_group(story, winner_name), title_name], true)
			Inbox.post("Storylines", "The %s has been hijacked" % title_name,
				"%s won the %s. The invaders now hold gold - the locker room has to answer." % [Personas.display(winner_name), title_name],
				"storyline:%s" % story.storyline_name)

	if counts and bool(stage.get("reveal", false)):
		story.heat = clampi(story.heat + int(round(delta * 1.5)), 0, 100)
		var unmasked: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
		var reveal_line: String = Personas.unmask(unmasked, "the reveal") if unmasked != null else ""
		_note(story, reveal_line if reveal_line != "" else "The mask came off.", true)
		conclude(story, story.heat, story.participants[0], "The mask came off: it was %s." % story.participants[0])
		notes.append("Storyline: %s concluded - %s!" % [story.storyline_name, story.grade])
		if reveal_line != "":
			notes.append(reveal_line)
		return notes

	if concludes:
		story.heat = clampi(story.heat + int(round(delta * 1.5)), 0, 100)
		var fallout: Array[String] = _mask_vs_hair_fallout(story, winner_name) if story.kind == UNMASKING else ([] as Array[String])
		var how: String = ("%s came out on top." % winner_name) if winner_name != "" else "The dust settled."
		if story.kind == CROSS_PROMO:
			# A one-person storyline: `winner_name` is its lead if they won the Showcase, "" if they lost it.
			fallout = _cross_promo_fallout(story, winner_name != "")
			how = ("%s repelled %s." % [story.participants[0], story.rival_name]) if winner_name != "" else ("%s won the war: %s fell in the Showcase." % [story.rival_name, story.participants[0]])
		elif story.kind == FACTION_WAR and winner_name != "":
			how = "%s won the war." % get_war_group(story, winner_name)
		elif (story.kind == INVASION or story.kind == MUTINY) and winner_name != "":
			fallout = _group_fallout(story, winner_name)
			how = String(fallout[0]) if not fallout.is_empty() else how
		# (Phase 76) The victim of an Injury Angle getting their revenge is the payoff the fans waited for.
		elif story.kind == INJURY_ANGLE and winner_name == story.participants[0]:
			story.heat = clampi(story.heat + RETURN_HEAT, 0, 100)
			how = "%s got their revenge on %s." % [story.participants[0], story.participants[1]]
		elif story.kind == LOVE_TRIANGLE and winner_name != "":
			how = "%s won the heart of %s." % [winner_name, story.participants[1]] if winner_name != story.participants[1] else "%s chose nobody - and walked out on top." % winner_name
		elif (story.kind == MENTOR or story.kind == COEXIST or story.kind == MOLE or story.kind == CORPORATE) and winner_name != "":
			fallout = _teamed_fallout(story, winner_name)
			how = String(fallout[0]) if not fallout.is_empty() else how
		conclude(story, story.heat, winner_name, how)
		notes.append("Storyline: %s concluded - %s!" % [story.storyline_name, story.grade])
		notes.append_array(fallout)
		return notes

	story.heat = clampi(story.heat + delta, 0, 100)
	var line: String = "Storyline: %s - heat %+d" % [story.storyline_name, delta]
	if not counts:
		if is_draw and bool(stage.get("payoff", false)):
			line += " (a time-limit draw doesn't settle the %s - book the rematch)" % ("title match" if story.kind == "Title Chase" else ("%s match" % stage["stipulation"] if stage.has("stipulation") else "payoff match"))
		elif bool(stage.get("payoff", false)):
			var wanted: String = "title match" if needs_title else ("%s match" % stage["stipulation"] if stage.has("stipulation") else "payoff match")
			if story.kind == LOVE_TRIANGLE and not all_in:
				wanted = "Triple Threat with all three, or the challenger against the rival"
			elif stage.has("stipulations") and not (stage["stipulations"] as Array).has(stipulation):
				wanted = "%s match" % " or ".join(PackedStringArray(stage["stipulations"] as Array))
			elif bool(stage.get("all_in", false)) and not all_in:
				wanted = "three-way match with all of them in it"
				if story.kind == MENTOR or story.kind == COEXIST:
					wanted = "match with the two of them on opposite sides"
				elif story.kind == MOLE:
					wanted = "match with %s against at least %d of the stable" % [story.participants[0], WAR_PAYOFF_PER_SIDE]
				elif story.kind == CORPORATE:
					wanted = "final stand - War Games, an Elimination Chamber or Elimination Rules, at least %d a side" % WAR_PAYOFF_PER_SIDE
				elif story.kind == MUTINY:
					wanted = "match with the challenger and the leader on opposite sides"
				elif GROUP_KINDS.has(story.kind):
					wanted = "war - it needs at least %d from each side" % WAR_PAYOFF_PER_SIDE
			line += " (this isn't the %s)" % wanted
		elif bool(stage.get("turn", false)):
			line += " (waiting for the Turn segment)"
		elif bool(stage.get("together", false)) and is_match:
			line += " (this stage needs them teaming, on the same side)"
		elif bool(stage.get("reveal", false)):
			line += " (waiting for the Reveal segment)"
		elif stage.has("segment"):
			line += " (waiting for a %s segment)" % stage["segment"]
		elif stage.has("segments"):
			line += " (waiting for %s)" % " or ".join(PackedStringArray((stage["segments"] as Array).map(func(k): return ("an " if String(k).begins_with("A") else "a ") + String(k))))
		elif bool(stage.get("hijack", false)):
			line += " (waiting for a title match between the sides)"
		notes.append(line)
		return notes

	story.beats_in_stage += 1
	if segment_kind == "Turn":
		_do_the_turn(story)
		line += " - %s turned on %s!" % [story.participants[0], story.participants[1]]
	# (Phase 86) The resentment in a Mentor's Shadow eats at their bond, beat by beat.
	if bool(stage.get("resentment", false)) and story.participants.size() >= 2:
		var protege: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
		var mentor: Wrestler = GameState.get_wrestler_by_name(story.participants[1])
		if protege != null and mentor != null:
			Relationships.change(protege, mentor, MENTOR_RESENTMENT, "resentment growing in %s's shadow" % mentor.wrestler_name)
			line += " - the resentment grows (bond %d)" % MENTOR_RESENTMENT
	if story.beats_in_stage >= int(stage["beats"]):
		# (Phase 67) A Mutiny's members choose their camp as Picking Sides completes.
		if bool(stage.get("sides", false)):
			line += " - " + _mutiny_take_sides(story)
		# (Phase 86) The Mole unmasks themselves: the stable falls apart.
		if bool(stage.get("mole_reveal", false)):
			line += " - " + _mole_reveal(story)
		_advance_stage(story)
		line += " - now at %s" % get_stage(story)["name"]
	notes.append(line)
	return notes


## (Phase 67) Picking Sides in a Mutiny: every member besides the challenger and the leader joins whoever they get on with better (a tie
## stays loyal). Rebuilds participants as [challenger, rebels..., leader, loyalists...] with `split` before the leader. Returns a line.
static func _mutiny_take_sides(story: Storyline) -> String:
	var challenger_name: String = story.participants[0]
	var leader_name: String = story.participants[mini(story.split, story.participants.size() - 1)]
	var challenger: Wrestler = GameState.get_wrestler_by_name(challenger_name)
	var rebels: Array[String] = [challenger_name]
	var loyalists: Array[String] = [leader_name]
	for member in story.participants:
		if member == challenger_name or member == leader_name:
			continue
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null and challenger != null and Relationships.get_bond(w, challenger_name) > Relationships.get_bond(w, leader_name):
			rebels.append(member)
		else:
			loyalists.append(member)
	var ordered: Array[String] = []
	ordered.append_array(rebels)
	ordered.append_array(loyalists)
	story.participants = ordered
	story.split = rebels.size()
	var text: String = "%s sided with %s; %s stood by %s" % [
		MatchTypes.join_names(rebels.slice(1)) if rebels.size() > 1 else "nobody", challenger_name,
		MatchTypes.join_names(loyalists.slice(1)) if loyalists.size() > 1 else "nobody", leader_name]
	_note(story, text + ".", true)
	return text


## (Phase 67) How an Invasion or a Mutiny ends for the people in it (the grade's usual rewards come on top in conclude). Returns lines, the
## first a one-line "how it ended":
## - Invasion: the defenders win -> the invaders are broken (their faction's chemistry -15, their morale -3); the invaders win -> they run
##   the place (popularity +3 each), the defenders' morale -3.
## - Mutiny: the challenger's side wins -> the challenger leads the stable, the old leader's morale -6 and chemistry -10; the leader's side
##   wins -> the challenger is thrown out of the stable (momentum -5) and the stable closes ranks (chemistry +5).
static func _group_fallout(story: Storyline, winner_name: String) -> Array[String]:
	var lines: Array[String] = []
	var first_won: bool = story.participants.find(winner_name) < story.split
	if story.kind == INVASION:
		var invaders: Faction = Factions.find_by_name(story.groups[0])
		if first_won:
			lines.append("%s won the takeover: the invaders run the promotion now." % story.groups[0])
			for member in get_side_members(story, 0):
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w != null:
					w.popularity = clampi(w.popularity + 3, 0, 100)
			for member in get_side_members(story, 1):
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w != null:
					w.morale = clampi(w.morale - 3, 0, 100)
		else:
			lines.append("%s repelled the invasion: %s is finished." % [story.groups[1], story.groups[0]])
			if invaders != null:
				invaders.chemistry = clampi(invaders.chemistry - 15, 0, 100)
			for member in get_side_members(story, 0):
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w != null:
					w.morale = clampi(w.morale - 3, 0, 100)
	elif story.kind == MUTINY:
		var faction: Faction = Factions.find_by_name(story.groups[0])
		var challenger_name: String = story.participants[0]
		var leader_name: String = story.participants[mini(story.split, story.participants.size() - 1)]
		if first_won:
			lines.append("%s overthrew %s and now leads %s." % [challenger_name, leader_name, story.groups[0]])
			if faction != null:
				Factions.set_leader(faction, challenger_name)
				faction.chemistry = clampi(faction.chemistry - 10, 0, 100)
			var old_leader: Wrestler = GameState.get_wrestler_by_name(leader_name)
			if old_leader != null:
				old_leader.morale = clampi(old_leader.morale - 6, 0, 100)
		else:
			lines.append("%s crushed the mutiny; %s is thrown out of %s." % [leader_name, challenger_name, story.groups[0]])
			var challenger: Wrestler = GameState.get_wrestler_by_name(challenger_name)
			if challenger != null:
				challenger.momentum = clampi(challenger.momentum - 5, -50, 50)
			if faction != null:
				faction.chemistry = clampi(faction.chemistry + 5, 0, 100)
				Factions.remove_member(faction, challenger_name, "was thrown out after a failed coup")
	for line in lines:
		_note(story, line, true)
	return lines


## (Phase 86) The Mole's Reveal: the infiltrator turns on the stable - its chemistry drops MOLE_REVEAL_CHEMISTRY, they are thrown out of
## it (if they had joined), and every member now hates them. Returns a line.
static func _mole_reveal(story: Storyline) -> String:
	var mole_name: String = story.participants[0]
	var stable_name: String = story.groups[1] if story.groups.size() > 1 else ""
	var stable: Faction = Factions.find_by_name(stable_name)
	if stable != null:
		stable.chemistry = clampi(stable.chemistry - MOLE_REVEAL_CHEMISTRY, 0, 100)
		Factions.remove_member(stable, mole_name, "was revealed as a mole")
	var mole: Wrestler = GameState.get_wrestler_by_name(mole_name)
	for member in get_side_members(story, 1):
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null and mole != null:
			Relationships.change(mole, w, -15, "turned on %s as a mole" % stable_name)
	var text: String = "%s was a mole all along and turned on %s (chemistry -%d)" % [mole_name, stable_name, MOLE_REVEAL_CHEMISTRY]
	_note(story, text + ".", true)
	Inbox.post("Storylines", "%s was the mole" % mole_name, "%s has turned on %s. The stable is in pieces - book the reckoning." % [mole_name, stable_name],
		"storyline:%s" % story.storyline_name)
	return text


## (Phase 86) How a Mentor's Shadow, a Co-Exist, a Mole or a Corporate Mandate ends for the people in it (the grade's rewards come on top in
## conclude). Returns lines, the first a one-line "how it ended":
## - Mentor's Shadow: the protégé wins -> popularity +MENTOR_PAYOFF_POPULARITY and momentum +MENTOR_PAYOFF_MOMENTUM; the mentor wins -> the
##   protégé's morale -3 (the old master still has it).
## - Co-Exist: the winner's momentum +3, the loser's morale -2 - the team is finished either way.
## - Mole: the infiltrator wins -> the stable's chemistry -10 and the infiltrator's popularity +3; the stable wins -> the infiltrator's
##   momentum -5 and the stable closes ranks (chemistry +5).
## - Corporate Mandate: the rebels win -> each rebel's popularity +3, the authority's morale -3; the authority wins -> the rebels' morale -3.
static func _teamed_fallout(story: Storyline, winner_name: String) -> Array[String]:
	var lines: Array[String] = []
	match story.kind:
		MENTOR:
			var protege: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
			if winner_name == story.participants[0]:
				lines.append("%s stepped out of %s's shadow." % [story.participants[0], story.participants[1]])
				if protege != null:
					protege.popularity = clampi(protege.popularity + MENTOR_PAYOFF_POPULARITY, 0, 100)
					protege.momentum = clampi(protege.momentum + MENTOR_PAYOFF_MOMENTUM, -50, 50)
					lines.append("%s: popularity +%d, momentum +%d" % [story.participants[0], MENTOR_PAYOFF_POPULARITY, MENTOR_PAYOFF_MOMENTUM])
			else:
				lines.append("%s proved the old master still has it." % story.participants[1])
				if protege != null:
					protege.morale = clampi(protege.morale - 3, 0, 100)
		COEXIST:
			var loser_name: String = story.participants[1] if winner_name == story.participants[0] else story.participants[0]
			lines.append("They couldn't co-exist: %s beat %s." % [winner_name, loser_name])
			var winner: Wrestler = GameState.get_wrestler_by_name(winner_name)
			var loser: Wrestler = GameState.get_wrestler_by_name(loser_name)
			if winner != null:
				winner.momentum = clampi(winner.momentum + 3, -50, 50)
			if loser != null:
				loser.morale = clampi(loser.morale - 2, 0, 100)
		MOLE:
			var stable: Faction = Factions.find_by_name(story.groups[1]) if story.groups.size() > 1 else null
			var mole: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
			if winner_name == story.participants[0]:
				lines.append("%s brought %s down from the inside." % [story.participants[0], story.groups[1]])
				if stable != null:
					stable.chemistry = clampi(stable.chemistry - 10, 0, 100)
				if mole != null:
					mole.popularity = clampi(mole.popularity + 3, 0, 100)
			else:
				lines.append("%s made the mole pay." % story.groups[1])
				if stable != null:
					stable.chemistry = clampi(stable.chemistry + 5, 0, 100)
				if mole != null:
					mole.momentum = clampi(mole.momentum - 5, -50, 50)
		CORPORATE:
			var rebels_won: bool = story.participants.find(winner_name) >= story.split
			lines.append(("%s broke the mandate: the locker room is free." % story.groups[1]) if rebels_won else ("%s crushed the rebellion: the office's rules stand." % story.groups[0]))
			for member in get_side_members(story, 1):
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w == null:
					continue
				if rebels_won:
					w.popularity = clampi(w.popularity + 3, 0, 100)
				else:
					w.morale = clampi(w.morale - 3, 0, 100)
			if rebels_won:
				for member in get_side_members(story, 0):
					var w: Wrestler = GameState.get_wrestler_by_name(member)
					if w != null:
						w.morale = clampi(w.morale - 3, 0, 100)
	for line in lines:
		_note(story, line, true)
	return lines


## Mask vs. Hair has been settled: the loser pays (a mask comes off, or - with no mask to lose - a head is shaved). Returns lines for the match's result.
static func _mask_vs_hair_fallout(story: Storyline, winner_name: String) -> Array[String]:
	var lines: Array[String] = []
	if winner_name == "":
		return lines
	var loser_name: String = story.participants[1] if winner_name == story.participants[0] else story.participants[0]
	var loser: Wrestler = GameState.get_wrestler_by_name(loser_name)
	if loser == null:
		return lines
	var text: String = Personas.unmask(loser, "lost the Mask vs. Hair match") if loser.masked else Personas.shave_head(loser)
	_note(story, text, true)
	lines.append("Mask vs. Hair: %s" % text)
	return lines


## Extra heat a counted Cross-Promotional segment earns: 1 for a small rival, up to 5 for one with a huge fan base.
static func _rival_heat(story: Storyline) -> int:
	var rival: Rival = Rivals.find(story.rival_name)
	return clampi(int(round(rival.fan_base / 20.0)), 1, 5) if rival != null else 0


## A Cross-Promotional Invasion has been settled in its Showcase: the rival feels it (the hotter the war, the more). Won: its momentum
## drops and it loses a few fans; lost: its momentum climbs. Logged on the rival. Returns a line for the match's result.
static func _cross_promo_fallout(story: Storyline, won: bool) -> Array[String]:
	var lines: Array[String] = []
	var rival: Rival = Rivals.find(story.rival_name)
	if rival == null or rival.folded:
		return lines
	var weight: float = story.heat / 100.0
	var promo: String = GameState.promotion.promotion_name
	var lead: String = Personas.display(story.participants[0])
	if won:
		rival.momentum = clampf(rival.momentum - (3.0 + 6.0 * weight), -30.0, 30.0)
		rival.fan_base = clampf(rival.fan_base - 2.0 * weight, 5.0, 98.0)
		Rivals.add_log(rival, "Lost the war with %s: %s stood tall in the Showcase." % [promo, lead])
		lines.append("Cross-Promotional: %s repelled %s - the rival's momentum takes a hit." % [lead, rival.rival_name])
	else:
		rival.momentum = clampf(rival.momentum + 2.0 + 4.0 * weight, -30.0, 30.0)
		Rivals.add_log(rival, "Won the war with %s: %s fell in the Showcase." % [promo, lead])
		lines.append("Cross-Promotional: %s won the war - %s is riding high." % [rival.rival_name, rival.rival_name])
	_note(story, lines[0], won)
	return lines


## Betrayal: the betrayer switches sides.
static func _do_the_turn(story: Storyline) -> void:
	story.turned = true
	var betrayer: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
	if betrayer != null:
		betrayer.disposition = "Face" if betrayer.disposition == "Heel" else "Heel"
		betrayer.momentum = clampi(betrayer.momentum + 5, -50, 50)
		_note(story, "%s turned on %s and is now a %s." % [betrayer.wrestler_name, story.participants[1], betrayer.disposition.to_lower()], true)
		# A betrayer who shares a tag team or stable with the victim walks out of it.
		Factions.on_betrayal(betrayer.wrestler_name, story.participants[1])
		# ...and they are bitter enemies from now on.
		var victim: Wrestler = GameState.get_wrestler_by_name(story.participants[1])
		if victim != null:
			Relationships.on_betrayal(betrayer, victim)


static func _advance_stage(story: Storyline) -> void:
	# (Phase 76) An Injury Angle's assault has landed: the victim is written off TV.
	if bool(get_stage(story).get("assault", false)):
		_write_off_victim(story)
	story.stage += 1
	story.beats_in_stage = 0
	_note(story, "Moved on to %s." % get_stage(story)["name"], true)


## (Phase 76) The Assault of an Injury Angle: the victim (participants[0]) is written off TV for INJURY_ANGLE_OUT_DAYS - a storyline absence
## (Wrestler.written_off_until_day), not a real injury - and the attack gets the fans talking (ASSAULT_HEAT).
static func _write_off_victim(story: Storyline) -> void:
	var victim: Wrestler = GameState.get_wrestler_by_name(story.participants[0])
	if victim == null:
		return
	var back_day: int = GameState.get_total_days_elapsed() + INJURY_ANGLE_OUT_DAYS
	victim.written_off_until_day = back_day
	story.heat = clampi(story.heat + ASSAULT_HEAT, 0, 100)
	_note(story, "%s was taken out by %s and written off TV until %s." % [story.participants[0], story.participants[1], GameState.get_date_from_total_days(back_day)], true)
	Inbox.post("Storylines", "%s written off TV" % story.participants[0],
		"%s's assault has written %s off TV for %d days (back on %s). They can still cut promos, but can't wrestle until then. Let %s gloat in the meantime - then book the return." % [
		story.participants[1], story.participants[0], INJURY_ANGLE_OUT_DAYS, GameState.get_date_from_total_days(back_day), story.participants[1]],
		"storyline:%s" % story.storyline_name, "writeoff:%s" % story.storyline_name)


## Heat gained (or lost) from a beat rated `stars` (0-5): 2 stars is +2,
## 3 stars +7, 4 stars +12, 5 stars +17; a bad beat costs heat.
static func _heat_delta(stars: float) -> int:
	return int(round((stars - 2.0) * 5.0)) + 2


# --- Ending a storyline -----------------------------------------------------------------------

static func get_grade(final_heat: int) -> String:
	if final_heat >= GRADE_CLASSIC:
		return "Classic"
	if final_heat >= GRADE_SUCCESS:
		return "Success"
	if final_heat >= GRADE_MIXED:
		return "Mixed"
	return "Flop"


## Ends a storyline with a payoff: works out the grade from `final_heat`,
## rewards or punishes the participants and tells the Boardroom.
## `winner_name` may be "" (an early wrap-up has no winner).
static func conclude(story: Storyline, final_heat: int, winner_name: String, how: String) -> void:
	story.status = "Completed"
	story.grade = get_grade(final_heat)
	story.outcome = how
	story.end_total_days = GameState.get_total_days_elapsed()

	var popularity_change: int = {"Classic": 8, "Success": 5, "Mixed": 2, "Flop": -2}[story.grade]
	var morale_change: int = {"Classic": 3, "Success": 2, "Mixed": 0, "Flop": -2}[story.grade]
	for participant in story.participants:
		var w: Wrestler = GameState.get_wrestler_by_name(participant)
		if w == null:
			continue
		w.popularity = clampi(w.popularity + popularity_change, 0, 100)
		w.morale = clampi(w.morale + morale_change, 0, 100)
		# (Phase 62: in a Faction War the whole winning group shares it. Phase 67: in any group storyline - a war, an invasion, a mutiny.)
		var on_winning_side: bool = participant == winner_name or (GROUP_KINDS.has(story.kind) and winner_name != "" and get_war_group(story, participant) == get_war_group(story, winner_name))
		if on_winning_side:
			w.momentum = clampi(w.momentum + 5, -50, 50)
		# A successful push makes a star.
		if story.kind == "Push" and (story.grade == "Classic" or story.grade == "Success"):
			w.star_power = clampi(w.star_power + 1, 0, 100)
		# ...and a completed comeback wipes the slump away (phase 62).
		if story.kind == REDEMPTION and (story.grade == "Classic" or story.grade == "Success"):
			w.momentum = maxi(w.momentum, 10)
			w.morale = clampi(w.morale + 4, 0, 100)

	_note(story, "Storyline complete: %s. %s" % [story.grade, how], story.grade != "Flop")
	Boardroom.record_storyline_result(story)
	# A classic goes on the creative team's record (phase 62 - Staff.record_classic).
	if story.grade == "Classic":
		Staff.record_classic(story.storyline_name)
	Inbox.post("Storylines", "%s: a %s" % [story.storyline_name, story.grade.to_lower()], "The storyline is over. %s" % how, "storyline:%s" % story.storyline_name)
	_trim_history()


## Wrap a storyline up early with no payoff match: it counts, but at 60% of its
## heat, since the fans were promised more.
static func wrap_up(story: Storyline) -> void:
	if story.is_active():
		conclude(story, int(round(story.heat * 0.6)), "", "Wrapped up early.")


## Drop a storyline. Dropping a hot one annoys the fans.
static func abandon(story: Storyline) -> void:
	if not story.is_active():
		return
	story.status = "Cancelled"
	story.end_total_days = GameState.get_total_days_elapsed()
	story.outcome = "Dropped."
	_note(story, "Storyline dropped.", false)
	if story.heat >= 50:
		Boardroom.record_dropped_storyline(story)
	_trim_history()


# --- Emergency replacements (phase 72) ----------------------------------------------------------------------------

## A replacement at least this close in standing (_standing: ability, popularity, star power) - or better - is one the fans accept.
const REPLACE_GAP: float = -5.0
const REPLACE_HEAT_ACCEPTED: int = 5
const REPLACE_HEAT_CONFUSED: int = 15


## Can this participant not carry on right now - gone from the roster, hurt, walked out, suspended or being repackaged? (Resting isn't a
## crisis: they are back in days.)
static func is_participant_unavailable(wrestler_name: String) -> bool:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	return w == null or w.is_injured or Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w)


## Why a participant can't carry on ("" if they can): "is injured (6 weeks)", "has left the promotion"...
static func describe_unavailable(wrestler_name: String) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null:
		return "has left the promotion"
	if w.is_injured:
		return "is injured (%s)" % UITheme.plural(w.injury_weeks_remaining, "week")
	if Resistance.is_walked_out(w):
		return "has walked out"
	if Discipline.is_suspended(w):
		return "is suspended"
	if Alignment.is_repackaging(w):
		return "is being repackaged"
	return ""


## "" if `new_name` could take `old_name`'s place in this storyline, or why not: it is running, `old_name` is in it and `new_name` isn't,
## `new_name` is on the roster, fit, and has room for another storyline - and fits the storyline's own rules (a masked wrestler for a
## masked storyline, the champion's slot only for the champion, someone who can hold the title being chased, a real comeback for a
## Redemption, nobody pushed twice, no enemies in a two- or three-person storyline, and the promotion's intergender policy).
static func check_replacement(story: Storyline, old_name: String, new_name: String) -> String:
	if story == null or not story.is_active():
		return "That storyline is over."
	var index: int = story.participants.find(old_name)
	if index < 0:
		return "%s isn't in %s." % [old_name, story.storyline_name]
	if story.participants.has(new_name):
		return "%s is already in %s." % [new_name, story.storyline_name]
	var w: Wrestler = GameState.get_wrestler_by_name(new_name)
	if w == null:
		return "%s isn't on your roster." % new_name
	if is_participant_unavailable(new_name):
		return "%s %s." % [w.get_display_name(), describe_unavailable(new_name)]
	if get_for_wrestler(new_name).size() >= MAX_PER_WRESTLER:
		return "%s is already in %d storylines." % [w.get_display_name(), MAX_PER_WRESTLER]
	var after: Array[String] = story.participants.duplicate()
	after[index] = new_name
	# The same checks a new storyline of this kind makes on its people.
	if (story.kind == MYSTERY or story.kind == UNMASKING) and not w.masked:
		return "%s isn't wearing a mask - a masked storyline needs someone who is." % w.get_display_name()
	if story.kind == "Title Chase" and index == 1:
		var title: Title = _find_title(story.title_name)
		if title == null or not title.holder_names.has(new_name):
			return "The other side of a title chase is the champion: only the %s champion can take that spot." % story.title_name
	if story.title_name != "" and (story.kind == "Title Chase" and index == 0 or story.kind == TRIANGLE):
		var prize: Title = _find_title(story.title_name)
		if prize != null and not Divisions.can_hold(w, prize):
			return "%s can't hold the %s." % [w.get_display_name(), story.title_name]
	if story.kind == REDEMPTION and not is_redemption_candidate(w):
		return "%s isn't coming back from a long injury or a slump." % w.get_display_name()
	if story.kind == "Push" or story.kind == REDEMPTION:
		for other in get_for_wrestler(new_name):
			if STREAK_KINDS.has(other.kind) or other.kind == "Push":
				return "%s is already on a push or a comeback." % w.get_display_name()
	if story.kind == CROSS_PROMO:
		for other in get_active():
			if other.kind == CROSS_PROMO and other != story and other.participants.has(new_name):
				return "%s is already leading a war with another promotion." % w.get_display_name()
	# (Phase 86) A replacement still has to fit the mentor / protégé gap, and be able to face the other one.
	if story.kind == MENTOR and after.size() >= 2:
		var gap_problem: String = check_mentor_pair(GameState.get_wrestler_by_name(after[0]), GameState.get_wrestler_by_name(after[1]))
		if gap_problem != "":
			return gap_problem
	if (story.kind == MENTOR or story.kind == COEXIST) and check_intergender_pair(after) != "":
		return check_intergender_pair(after)
	if not GROUP_KINDS.has(story.kind) and after.size() >= 2:
		var refusal: String = Relationships.get_refusal(after)
		if refusal != "":
			return refusal
		# Two of them in the same storyline already?
		for other in get_active():
			if other != story and other.kind == story.kind and after.size() == 2 and other.participants.has(after[0]) and other.participants.has(after[1]):
				return "%s and %s already have a storyline together." % [after[0], after[1]]
	var gender_problem: String = Divisions.check_mixed(after)
	if gender_problem != "":
		return gender_problem
	return ""


## An emergency replacement (phase 72): `new_name` takes `old_name`'s place - the same slot (so the same role or side), with the stage and
## the beats so far kept. How the fans take it depends on the drop in standing (_standing): at least as big a star, or within REPLACE_GAP,
## costs REPLACE_HEAT_ACCEPTED heat; a big step down costs REPLACE_HEAT_CONFUSED. Returns {"ok": bool, "error": String, "heat_lost": int,
## "gap": float, "text": String (the line added to the storyline's news)}.
static func replace_participant(story: Storyline, old_name: String, new_name: String) -> Dictionary:
	var problem: String = check_replacement(story, old_name, new_name)
	if problem != "":
		return {"ok": false, "error": problem, "heat_lost": 0, "gap": 0.0, "text": ""}
	var newcomer: Wrestler = GameState.get_wrestler_by_name(new_name)
	var departing: Wrestler = GameState.find_wrestler_anywhere(old_name)
	var gap: float = _standing(newcomer) - _standing(departing) if departing != null else 0.0
	var accepted: bool = gap >= REPLACE_GAP
	var heat_lost: int = REPLACE_HEAT_ACCEPTED if accepted else REPLACE_HEAT_CONFUSED
	var text: String = ("Fans understood the emergency replacement of %s with %s." if accepted else "Fans were left confused by %s abruptly taking %s's spot.") % (
		[Personas.display(old_name), Personas.display(new_name)] if accepted else [Personas.display(new_name), Personas.display(old_name)])
	story.participants[story.participants.find(old_name)] = new_name
	story.heat = clampi(story.heat - heat_lost, 0, 100)
	_note(story, text, accepted)
	Inbox.post("Storylines", "%s: a new face" % story.storyline_name, "%s %s" % [text, ("%s %s." % [Personas.display(old_name), describe_unavailable(old_name)]) if describe_unavailable(old_name) != "" else ""],
		"storyline:%s" % story.storyline_name)
	return {"ok": true, "error": "", "heat_lost": heat_lost, "gap": gap, "text": text}


## A wrestler has left the promotion (released): their storylines end.
static func on_wrestler_left(wrestler_name: String) -> void:
	for story in get_for_wrestler(wrestler_name):
		# (Phase 62) A war goes on without them while both groups still have someone.
		if _drop_member(story, wrestler_name):
			continue
		story.status = "Cancelled"
		story.end_total_days = GameState.get_total_days_elapsed()
		story.outcome = "%s left the promotion." % wrestler_name
		_note(story, story.outcome, false)
	_trim_history()


## (Phase 62) Takes a departed member out of a Faction War. True if the war goes on (both groups still have someone); false for any other
## kind of storyline, or a group left empty. (Phase 67: any group storyline - but a Mutiny can't go on without its challenger or its leader.)
static func _drop_member(story: Storyline, wrestler_name: String) -> bool:
	if not GROUP_KINDS.has(story.kind):
		return false
	var index: int = story.participants.find(wrestler_name)
	if index < 0:
		return true
	if story.kind == MUTINY and (index == 0 or index == story.split):
		return false
	var first_left: int = story.split - (1 if index < story.split else 0)
	var second_left: int = story.participants.size() - story.split - (0 if index < story.split else 1)
	if first_left <= 0 or second_left <= 0:
		return false
	story.participants.remove_at(index)
	if index < story.split:
		story.split -= 1
	_note(story, "%s is out of the war." % wrestler_name, false)
	return true


static func find_by_name(story_name: String) -> Storyline:
	for story in GameState.storylines:
		if story.storyline_name == story_name and story.is_active():
			return story
	return null


# --- Emergency substitutes in a booked segment ---------------------------------------------------

## The people booked in an unrun segment who can't appear (injured, walked out, suspended, repackaging, or gone). A post-match angle's
## people follow its match, so it never has any here.
static func get_unavailable_in_segment(segment: Dictionary) -> Array[String]:
	var missing: Array[String] = []
	if String(segment.get("result", "")) != "" or Angles.is_angle(segment):
		return missing
	for person in segment.get("wrestlers", []):
		if MatchTypes.get_ringside_problem(GameState.get_wrestler_by_name(String(person))) != "":
			missing.append(String(person))
	return missing


## Who could step into a segment for `old_name`: in a storyline segment, the storyline's other participants (the promo has to still
## make sense - someone new to the story needs the storyline's own replacement, see replace_participant); in a standalone one, anyone fit
## to work. Never someone already in it; the show's brand rules apply.
static func get_segment_substitutes(show: Show, segment: Dictionary) -> Array[Wrestler]:
	var result: Array[Wrestler] = []
	var in_segment: Array = segment.get("wrestlers", [])
	var story: Storyline = find_by_name(String(segment.get("storyline", ""))) if String(segment.get("storyline", "")) != "" else null
	var pool: Array[Wrestler] = []
	if story != null:
		for participant in story.participants:
			var w: Wrestler = GameState.get_wrestler_by_name(participant)
			if w != null:
				pool.append(w)
	else:
		pool.assign(GameState.roster)
	for w in pool:
		if not in_segment.has(w.wrestler_name) and MatchTypes.get_ringside_problem(w) == "" and Brands.check_card(show, [w.wrestler_name]) == "":
			result.append(w)
	return result


## Swaps `new_name` into the segment in `old_name`'s place (everything else - kind, storyline, intent, length - stays). Returns "" or why not.
static func substitute_in_segment(show: Show, segment: Dictionary, old_name: String, new_name: String) -> String:
	if String(segment.get("result", "")) != "":
		return "That segment has already run."
	var people: Array = segment.get("wrestlers", [])
	var index: int = people.find(old_name)
	if index < 0:
		return "%s isn't in that segment." % old_name
	var allowed: bool = false
	for w in get_segment_substitutes(show, segment):
		if w.wrestler_name == new_name:
			allowed = true
	if not allowed:
		var story_name: String = String(segment.get("storyline", ""))
		if story_name != "":
			return "%s isn't part of \"%s\" (or can't appear tonight) - bring them into the storyline first." % [new_name, story_name]
		return "%s can't appear on this show tonight." % new_name
	people[index] = new_name
	return ""


# --- Suggest Storyline Card (phase 76) ------------------------------------------------------------------------------

## What the card of `show` could use, most important first: [{"type": "match" | "segment", "label", "reason", "storyline" (its name, or
## ""), "match" (a MatchTypes.make Dictionary - its winner is only a default: the booker picks it when adding) or "segment" (a Show.segments
## entry), "minutes"}]. In order:
##   - the next beat of every running storyline not on the card yet, hottest first: its payoff match when it's there (a title match for a
##     title chase, a Triple Threat for a triangle, the stipulation it needs), else the segment its stage needs (a Turn, a Reveal, a Raid, a
##     beatdown for an assault or the interferences...), a win for a push, a promo or a confrontation;
##   - a defence for every singles champion who isn't booked (against the most popular contender who can hold it);
##   - a grudge match for up to SUGGESTED_RIVALRIES pairs who dislike each other but aren't in a storyline together.
## Only people fit to appear (MatchTypes.get_ringside_problem - talking segments only need them there), who aren't on the card or already
## suggested, and allowed on the show's brand (Brands.check_card); never more than the card's running time has room for, or SUGGESTIONS_MAX.
static func get_card_suggestions(show: Show) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if show == null or show.is_completed or show.is_cancelled:
		return found
	var used: Array[String] = Market.get_card_names(show)
	var timing: Dictionary = Shows.get_timing(show)
	var room: Array[int] = [int(timing["max"]) - int(timing["booked"])]
	var featured: Array[Storyline] = get_featured_on(show)
	var stories: Array[Storyline] = get_active()
	stories.sort_custom(func(a: Storyline, b: Storyline) -> bool: return a.heat > b.heat)
	for story in stories:
		if featured.has(story):
			continue
		_add_suggestion(found, room, used, show, _suggest_for_story(show, story, used))
	var defences: int = 0
	for title in GameState.titles:
		if defences >= SUGGESTED_DEFENCES:
			break
		if _add_suggestion(found, room, used, show, _suggest_defence(show, title, used)):
			defences += 1
	var rivalries: int = 0
	for pair in Relationships.get_roster_pairs(-Relationships.DISLIKE):
		if rivalries >= SUGGESTED_RIVALRIES:
			break
		var value: int = int(pair["v"])
		if value > Relationships.DISLIKE or value <= Relationships.ENEMY:
			continue
		var a: Wrestler = pair["a"]
		var b: Wrestler = pair["b"]
		var together: bool = false
		for story in get_active():
			if story.participants.has(a.wrestler_name) and story.participants.has(b.wrestler_name):
				together = true
		if together or not _can_suggest(show, [a.wrestler_name, b.wrestler_name], used, true):
			continue
		var grudge: Dictionary = MatchTypes.make("Singles", "Standard", [[a.wrestler_name], [b.wrestler_name]], 0)
		if _add_suggestion(found, room, used, show, {"type": "match", "label": "%s vs %s" % [a.wrestler_name, b.wrestler_name], "storyline": "",
				"reason": "They %s backstage - a grudge match could start something." % Relationships.get_word(value).to_lower(), "match": grudge}):
			rivalries += 1
	return found


## Adds a suggestion if it is valid and fits in the running time left (`room` [minutes], shrunk as suggestions are added) and under
## SUGGESTIONS_MAX; its people are then `used`. True if added.
static func _add_suggestion(found: Array[Dictionary], room: Array[int], used: Array[String], show: Show, suggestion: Dictionary) -> bool:
	if suggestion.is_empty() or found.size() >= SUGGESTIONS_MAX:
		return false
	var names: Array[String] = []
	var minutes: int = 0
	if suggestion["type"] == "match":
		var match_data: Dictionary = suggestion["match"]
		if MatchTypes.validate(match_data) != "":
			return false
		names = MatchTypes.get_participants(match_data)
		minutes = Shows.get_match_minutes(match_data)
	else:
		for person in suggestion["segment"]["wrestlers"]:
			names.append(String(person))
		minutes = Shows.get_segment_minutes(suggestion["segment"])
	if minutes > room[0] or Brands.check_card(show, names) != "":
		return false
	room[0] -= minutes
	suggestion["minutes"] = minutes
	for person in names:
		if not used.has(person):
			used.append(person)
	found.append(suggestion)
	return true


## Everyone here is on the roster, not on the card or suggested yet, and can appear: fit to work (`physical`), or just there to talk.
static func _can_suggest(show: Show, names: Array, used: Array[String], physical: bool) -> bool:
	for person in names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(person))
		if w == null or used.has(String(person)):
			return false
		var problem: String = MatchTypes.get_ringside_problem(w)
		if physical and problem != "":
			return false
		if not physical and problem in ["walked out", "being repackaged", "suspended"]:
			return false
	return Brands.check_card(show, names) == ""


## The next beat of one storyline for this card, or {} if its people can't make it.
static func _suggest_for_story(show: Show, story: Storyline, used: Array[String]) -> Dictionary:
	var stage: Dictionary = get_stage(story)
	var people: Array[String] = story.participants.duplicate()
	var reason: String = "%s (%s, heat %s) - %s" % [story.storyline_name, stage["name"], get_heat_label(story.heat), stage.get("hint", "")]
	# A push or a comeback wants a win; a war with another promotion its showcase match.
	if STREAK_KINDS.has(story.kind) or (story.kind == CROSS_PROMO and bool(stage.get("payoff", false))):
		var opponent: String = _pick_opponent(show, people[0], used)
		if opponent == "" or not _can_suggest(show, [people[0], opponent], used, true):
			return {}
		return {"type": "match", "label": "%s vs %s" % [people[0], opponent], "storyline": story.storyline_name, "reason": reason,
			"match": MatchTypes.make("Singles", "Standard", [[people[0]], [opponent]], 0)}
	# The payoff match.
	if bool(stage.get("payoff", false)) and not GROUP_KINDS.has(story.kind):
		if people.size() < 2 or not _can_suggest(show, people, used, true):
			return {}
		var match_data: Dictionary = {}
		if THREE_WAY_KINDS.has(story.kind):
			match_data = MatchTypes.make("Triple Threat", "Standard", [[people[0]], [people[1]], [people[2]]], 0, story.title_name if story.kind == TRIANGLE else "")
		elif story.kind == "Title Chase":
			match_data = MatchTypes.make("Singles", "Standard", [[people[0]], [people[1]]], 0, story.title_name)
		else:
			# (Phase 86: a Co-Exist blow-off is suggested as the first of its allowed stipulations.)
			var suggested_stip: String = String((stage["stipulations"] as Array)[0]) if stage.has("stipulations") else String(stage.get("stipulation", "Standard"))
			match_data = MatchTypes.make("Singles", suggested_stip, [[people[0]], [people[1]]], 0)
		return {"type": "match", "label": " vs ".join(people) + ((" (%s)" % story.title_name) if story.title_name != "" and story.kind != CROSS_PROMO else ""),
			"storyline": story.storyline_name, "reason": reason, "match": match_data}
	# Otherwise the segment the stage needs.
	var kind: String = "Promo"
	var lead: String = people[0]
	if bool(stage.get("turn", false)):
		kind = "Turn"
	elif bool(stage.get("reveal", false)):
		kind = "Reveal"
	elif stage.has("segment"):
		kind = String(stage["segment"])
	elif stage.has("segments"):
		kind = String((stage["segments"] as Array)[0])
	elif GROUP_KINDS.has(story.kind):
		kind = "Group Promo"
	elif story.kind == INJURY_ANGLE and people.size() >= 2:
		# While the victim is away, the attacker gloats.
		kind = "Promo"
		lead = people[1]
	elif people.size() >= 2:
		kind = "Confrontation"
	if not get_available_segment_kinds(story).has(kind) and not ["Turn", "Reveal"].has(kind):
		kind = "Promo"
	var segment_people: Array[String] = get_segment_people(story, kind, lead)
	var physical: bool = not CardFlow.TALKING_SEGMENTS.has(kind)
	# (Phase 87) A group brawl goes ahead with the majority who are free (get_group_segment_quorum).
	if not _can_suggest(show, segment_people, used, physical) and int(SEGMENT_KINDS[kind]["people"]) != 1:
		var quorum: Array[String] = get_group_segment_quorum(story, segment_people, func(person: String) -> bool: return _can_suggest(show, [person], used, physical))
		if not quorum.is_empty() and Brands.check_card(show, quorum) == "":
			segment_people = quorum
	if not _can_suggest(show, segment_people, used, physical):
		# A physical segment someone can't do: a promo from whoever can.
		kind = "Promo"
		lead = ""
		for person in people:
			if _can_suggest(show, [person], used, false):
				lead = person
				break
		if lead == "":
			return {}
		segment_people = [lead] as Array[String]
	var segment: Dictionary = {"storyline": story.storyline_name, "kind": kind, "wrestlers": segment_people, "minutes": Shows.default_segment_minutes(kind), "result": ""}
	return {"type": "segment", "label": "%s: %s" % [kind, ", ".join(segment_people)], "storyline": story.storyline_name, "reason": reason, "segment": segment}


## A title defence for a singles champion who isn't booked: against the most popular contender who can hold it and is free. {} if none.
static func _suggest_defence(show: Show, title: Title, used: Array[String]) -> Dictionary:
	if not title.is_active or title.is_vacant or title.is_team_title() or title.holder_names.is_empty():
		return {}
	var champion: String = title.holder_names[0]
	if not _can_suggest(show, [champion], used, true):
		return {}
	var contenders: Array[Wrestler] = GameState.roster.duplicate()
	contenders.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	for w in contenders:
		if w.wrestler_name == champion or not Divisions.can_hold(w, title) or not _can_suggest(show, [champion, w.wrestler_name], used, true):
			continue
		return {"type": "match", "label": "%s (c) vs %s - %s" % [champion, w.wrestler_name, title.title_name], "storyline": "",
			"reason": "The %s champion isn't on the card: a defence against %s, the most popular contender." % [title.title_name, w.wrestler_name],
			"match": MatchTypes.make("Singles", "Standard", [[champion], [w.wrestler_name]], 0, title.title_name)}
	return {}


## An opponent for a push or a showcase: the free wrestler closest in popularity (a push wants a credible win). "" if nobody.
static func _pick_opponent(show: Show, wrestler_name: String, used: Array[String]) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null:
		return ""
	var best: String = ""
	var best_gap: int = 999
	for other in GameState.roster:
		if other == w or not _can_suggest(show, [wrestler_name, other.wrestler_name], used, true):
			continue
		if Relationships.get_refusal([wrestler_name, other.wrestler_name]) != "" or Divisions.check_mixed([wrestler_name, other.wrestler_name]) != "":
			continue
		var gap: int = absi(other.popularity - w.popularity)
		if gap < best_gap:
			best_gap = gap
			best = other.wrestler_name
	return best


## Puts a suggestion on the card (at the end of the running order). `winner_side` is the booker's pick for a match (-1 keeps the default).
## Returns "" or why it can't go on now (the card has changed since it was suggested).
static func apply_card_suggestion(show: Show, suggestion: Dictionary, winner_side: int = -1) -> String:
	if show.is_completed or show.is_cancelled:
		return "That show has already happened."
	var on_card: Array[String] = Market.get_card_names(show)
	if suggestion["type"] == "match":
		var match_data: Dictionary = (suggestion["match"] as Dictionary).duplicate(true)
		if winner_side >= 0 and winner_side < (match_data["sides"] as Array).size():
			match_data["winner_side"] = winner_side
		for person in MatchTypes.get_participants(match_data):
			if on_card.has(person):
				return "%s is already on the card." % person
		var invalid: String = MatchTypes.validate(match_data)
		if invalid != "":
			return invalid
		var brand_problem: String = Brands.check_card(show, MatchTypes.get_participants(match_data))
		if brand_problem != "":
			return brand_problem
		CardFlow.place_at_end(show, match_data)
		show.matches.append(match_data)
		return ""
	var segment: Dictionary = (suggestion["segment"] as Dictionary).duplicate(true)
	var brand_issue: String = Brands.check_card(show, segment["wrestlers"])
	if brand_issue != "":
		return brand_issue
	CardFlow.place_at_end(show, segment)
	show.segments.append(segment)
	return ""


# --- Every week ---------------------------------------------------------------------------------

## From GameState._process_new_week: unfed storylines cool off, and one that has
## gone cold for good fizzles out.
static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for story in get_active():
		var gone: bool = false
		for participant in story.participants.duplicate():
			if GameState.get_wrestler_by_name(participant) == null and not _drop_member(story, participant):
				gone = true
		if gone:
			story.status = "Cancelled"
			story.end_total_days = today
			story.outcome = "A participant left."
			_note(story, story.outcome, false)
			continue
		# A war with a promotion that has gone out of business is over.
		if story.kind == CROSS_PROMO:
			var rival: Rival = Rivals.find(story.rival_name)
			if rival == null or rival.folded:
				story.status = "Cancelled"
				story.end_total_days = today
				story.outcome = "%s went out of business." % story.rival_name
				_note(story, story.outcome, false)
				continue

		var days_unfed: int = today - story.last_beat_day
		if days_unfed < 7:
			continue

		var decay: float = 5.0 if days_unfed >= 28 else 3.0
		decay *= Staff.get_heat_decay_multiplier()
		# Nobody can carry on a feud from a hospital bed.
		for participant in story.participants:
			var w: Wrestler = GameState.get_wrestler_by_name(participant)
			# (Phase 76: nor while written off TV by an Injury Angle - the absence is the story.)
			if w != null and (w.is_injured or is_written_off(w)):
				decay *= 0.5
				break
		story.heat = clampi(story.heat - int(round(decay)), 0, 100)

		if days_unfed >= 28 and not story.went_cold_noted:
			story.went_cold_noted = true
			_note(story, "Fans are losing interest - nothing has happened for %d days." % days_unfed, false)
			Inbox.post("Storylines", "%s is going cold" % story.storyline_name, "Nothing has happened in this storyline for %d days. Book a segment or a match before it dies." % days_unfed, "storyline:%s" % story.storyline_name, "cold:%s:%d" % [story.storyline_name, story.start_total_days])
		if story.heat <= 5 and days_unfed >= 42:
			story.status = "Cancelled"
			story.end_total_days = today
			story.outcome = "Fizzled out."
			_note(story, "The storyline fizzled out from neglect.", false)
			Inbox.post("Storylines", "%s fizzled out" % story.storyline_name, "The storyline was neglected for too long and the fans stopped caring.", "res://ui/screens/storylines_screen.tscn")
	_trim_history()


# --- Internals --------------------------------------------------------------------------------------

static func _find_title(title_name: String) -> Title:
	for title in GameState.titles:
		if title.title_name == title_name:
			return title
	return null


static func _note(story: Storyline, text: String, good: bool) -> void:
	story.log.append({
		"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()),
		"text": text,
		"good": good,
	})
	while story.log.size() > LOG_LENGTH:
		story.log.pop_front()


## Only the most recent finished storylines are kept.
static func _trim_history() -> void:
	var finished: Array[Storyline] = []
	for story in GameState.storylines:
		if not story.is_active():
			finished.append(story)
	while finished.size() > HISTORY_KEPT:
		GameState.storylines.erase(finished.pop_front())
