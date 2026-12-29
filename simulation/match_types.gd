extends RefCounted
class_name MatchTypes

## The catalogue of match types and the helpers for booked matches - pure
## logic, no UI. A booked match is a plain Dictionary stored in Show.matches:
##
##   {
##     "type": "Tag Team",              # a key of FORMATS
##     "stipulation": "Standard",       # a key of STIPULATIONS
##     "sides": [["A", "B"], ["C", "D"]],   # wrestler names, one array per side
##     "winner_side": 0,                # index into sides (YOU choose - it is a work)
##     "is_title_match": false, "title_name": "",
##     "minutes": 10,                   # how long it runs (see Shows.get_match_minutes)
##     "directive": "Standard",         # a key of DIRECTIVES: how it is worked (Work Safe, Steal the Show, Squash, Cool-Down)
##     "finish": "Clean Pinfall",       # a key of FINISHES: how it ends (Submission, Count-Out, Disqualification, Interference / Screwjob)
##     "interferer": "",                # for an interference finish: the roster wrestler who gets involved ("" = anonymous)
##     "distractor": "",                # (phase 78, optional) for a Distraction / Roll-up or Backfired Interference: who causes it ("" = inferred)
##     "guest_commentator": "",         # (phase 78, optional) a roster wrestler on commentary for this match - no wear, an appearance
##     "guest_referee": "",             # (phase 85, optional) a wrestler not in the match, or a Referee / Manager / Road Agent on staff
##     "ref_bias": 0,                   # (phase 85, optional) -1 favours side 1, 1 side 2, 0 impartial; left out = inferred on the night
##     "ref_result": {...},             # (phase 85, added when run) {"referee", "bias", "call" ("fast", "slow" or ""), "bump", "heat"}
##     "distractor_used": "",           # (phase 78, added when run) who actually caused a distraction / backfire (named or inferred)
##     "protect_finish": false,         # a tightly scripted finish: no audible can overturn the winner (see Audibles)
##     "audible": {...},                # added when the show is run, only if the match went off script (see Audibles)
##     "briefcase_target": "Any",       # (Briefcase Ladder only) the title the briefcase is good for: a title_name, or "Any" singles title
##     "cash_in": "Name",               # (a briefcase cash-in match only) the holder cashing in - see event_detail_screen
##     "lumberjacks": ["E", "F"],       # (Lumberjack only, optional) who surrounds the ring - see get_lumberjacks (none = unnamed extras)
##     "tournament_id": "tournament_1", # (a tournament bout only, phase 55) the Tournament it belongs to - see get_tournament_id
##     "tournament_match_index": 2,     # (with tournament_id) which bout: an index into Tournament.bracket_matches
##     "tournament_resolved": true,     # (phase 68) a bout booked with an empty side (still to be decided) whose line-up has since been filled in
##     "entry_spots": {"A": 30},        # (phase 57, entry-order formats only, optional) booked entry numbers; the rest are drawn - see takes_entry_spots
##     "target_eliminations": {"A": 10},# (phase 57, elimination formats only, optional) how many a wrestler is booked to throw out
##     "iron_man": "B",                 # (phase 57, crowd formats only, optional) who is booked to last the longest stretch
##     "retirement_match": "C",         # (phase 61, optional) this is C's farewell - see Lifecycle.get_retirement_match_bonus
##     "result": "",                    # "" until the show is run
##   }
## (Once run, a crowd, timed-entry or elimination match also carries "eliminations" [{"name", "eliminated_by", "by" (the same name - phase 57),
## "order", "minute", "seconds"}], a timed-entry or gauntlet match "entrances" [{"name", "number", "seconds"}] and "entry_interval" (seconds), and -
## phase 57 - "milestones" {"iron_man", "iron_man_seconds", "most_eliminations", "most_eliminations_count"} (whichever were earned) - see
## MatchEngine._plan_crowd_match.)
## (Matches booked before directives and finishes existed simply lack the last three keys: read them with get_match_directive / get_match_finish.)
##
## A match has a FORMAT (who is in it and how they are split up: Singles, Tag
## Team, Triple Threat, Battle Royal ...) and a STIPULATION (the rules: Standard,
## Steel Cage, Ladder ...). Every combination the rules allow is bookable.
## MatchEngine turns a match into star ratings using the numbers below.

## Formats. Fields:
##   group    - heading in the picker
##   sides    - fixed team sizes, e.g. [2, 2] (two teams of two)
##   royal    - {min, max}: a free-for-all of that many individuals (Battle Royal ...)
##   quality  - points added to match quality (big matches are messier: negative)
##   crowd    - points added to crowd reaction (more names, more spectacle)
##   injury   - multiplies each wrestler's injury chance
##   wear     - multiplies the condition each wrestler loses
##   cost     - extra production cost as a fraction of the tier's show production
##   titles   - can a title be on the line?
##   fixed_stip - the stipulation is built into the format
##   elimination - wrestlers are eliminated one by one (the result carries the elimination order - see MatchEngine._plan_crowd_match)
##   mixed    - (Mixed Tag Team) every side is one man and one woman, and men only face men and women only women (see Divisions)
##   length_as - the format whose usual running time this one borrows (see get_length_format)
const MIXED_TAG: String = "Mixed Tag Team"
const FORMATS: Dictionary = {
	"Singles": {
		"group": "Standard", "sides": [1, 1], "quality": 0.0, "crowd": 0.0, "injury": 1.0, "wear": 1.0, "cost": 0.0, "titles": true,
		"blurb": "One on one.",
	},
	"Tag Team": {
		"group": "Standard", "sides": [2, 2], "quality": 1.0, "crowd": 1.0, "injury": 1.0, "wear": 0.9, "cost": 0.0, "titles": true,
		"blurb": "Two teams of two. A proper tag team works better together.",
	},
	"Mixed Tag Team": {
		"group": "Standard", "sides": [2, 2], "quality": 0.0, "crowd": 2.0, "injury": 1.0, "wear": 0.9, "cost": 0.0, "titles": false,
		"mixed": true, "length_as": "Tag Team",
		"blurb": "A man and a woman on each side. Men only face men and women only face women: tag in a partner of the other gender and the other side has to switch too. A close-knit pair handles the switches best.",
	},
	"Six-Man Tag": {
		"group": "Team Matches", "sides": [3, 3], "quality": 0.0, "crowd": 2.0, "injury": 1.0, "wear": 0.8, "cost": 0.0, "titles": true,
		"blurb": "Two teams of three.",
	},
	"Eight-Man Tag": {
		"group": "Team Matches", "sides": [4, 4], "quality": -1.0, "crowd": 3.0, "injury": 1.0, "wear": 0.7, "cost": 0.0, "titles": false,
		"blurb": "Two teams of four.",
	},
	"Ten-Man Tag": {
		"group": "Team Matches", "sides": [5, 5], "quality": -2.0, "crowd": 4.0, "injury": 1.0, "wear": 0.6, "cost": 0.0, "titles": false,
		"blurb": "Two teams of five. Add Elimination Rules for a Survivor Series-style main event.",
	},
	"2-on-1 Handicap": {
		"group": "Handicap", "sides": [2, 1], "quality": -1.0, "crowd": 0.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "titles": false,
		"blurb": "Two against one. Side 1 is the pair, side 2 the lone wrestler.",
	},
	"3-on-1 Handicap": {
		"group": "Handicap", "sides": [3, 1], "quality": -2.0, "crowd": 1.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "titles": false,
		"blurb": "Three against one.",
	},
	"3-on-2 Handicap": {
		"group": "Handicap", "sides": [3, 2], "quality": -1.0, "crowd": 1.0, "injury": 1.1, "wear": 0.9, "cost": 0.0, "titles": false,
		"blurb": "Three against two.",
	},
	"4-on-3 Handicap": {
		"group": "Handicap", "sides": [4, 3], "quality": -2.0, "crowd": 2.0, "injury": 1.1, "wear": 0.8, "cost": 0.0, "titles": false,
		"blurb": "Four against three.",
	},
	"Triple Threat": {
		"group": "Multi-Way", "sides": [1, 1, 1], "quality": -1.0, "crowd": 1.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "titles": true,
		"blurb": "Three wrestlers, every one for themselves.",
	},
	"Fatal Four-Way": {
		"group": "Multi-Way", "sides": [1, 1, 1, 1], "quality": -2.0, "crowd": 2.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "titles": true,
		"blurb": "Four wrestlers, every one for themselves.",
	},
	"Five-Way": {
		"group": "Multi-Way", "sides": [1, 1, 1, 1, 1], "quality": -3.0, "crowd": 3.0, "injury": 1.1, "wear": 0.9, "cost": 0.0, "titles": true,
		"blurb": "Five wrestlers, every one for themselves.",
	},
	"Six-Way": {
		"group": "Multi-Way", "sides": [1, 1, 1, 1, 1, 1], "quality": -3.0, "crowd": 3.0, "injury": 1.1, "wear": 0.9, "cost": 0.0, "titles": true,
		"blurb": "Six wrestlers, every one for themselves.",
	},
	"Triple Threat Tag": {
		"group": "Multi-Team", "sides": [2, 2, 2], "quality": -2.0, "crowd": 3.0, "injury": 1.1, "wear": 0.8, "cost": 0.0, "titles": true,
		"blurb": "Three teams of two in one match.",
	},
	"Fatal Four-Way Tag": {
		"group": "Multi-Team", "sides": [2, 2, 2, 2], "quality": -3.0, "crowd": 4.0, "injury": 1.1, "wear": 0.8, "cost": 0.0, "titles": true,
		"blurb": "Four teams of two in one match.",
	},
	"Triple Threat Six-Man": {
		"group": "Multi-Team", "sides": [3, 3, 3], "quality": -3.0, "crowd": 4.0, "injury": 1.1, "wear": 0.7, "cost": 0.0, "titles": false,
		"blurb": "Three teams of three in one match.",
	},
	"Battle Royal": {
		"group": "Battle Royals", "royal": {"min": 8, "max": 20}, "quality": -6.0, "crowd": 2.0, "injury": 0.6, "wear": 0.6, "cost": 0.0, "titles": false,
		"elimination": true, "stips": ["Standard", "Briefcase Ladder"],
		"blurb": "A crowd of wrestlers in the ring at once; over the top rope to be eliminated. Last one in wins. Nobody is buried by a battle royal.",
	},
	"Royal Rumble": {
		"group": "Battle Royals", "royal": {"min": 20, "max": 30}, "quality": -3.0, "crowd": 10.0, "injury": 0.7, "wear": 0.7, "cost": 0.4, "titles": false,
		"elimination": true, "stips": ["Standard"],
		"blurb": "Timed entries, one every couple of minutes, and a huge event feel. Expensive to stage, and a big crowd-pleaser.",
	},
	"Gauntlet": {
		"group": "Battle Royals", "royal": {"min": 4, "max": 6}, "quality": -3.0, "crowd": 2.0, "injury": 1.0, "wear": 1.3, "cost": 0.0, "titles": false,
		"elimination": true, "stips": ["Standard"],
		"blurb": "Wrestlers enter one at a time and fight until everyone else has been beaten.",
	},
	"Elimination Chamber": {
		"group": "Spectacles", "sides": [1, 1, 1, 1, 1, 1], "quality": -1.0, "crowd": 6.0, "injury": 1.5, "wear": 1.4, "cost": 0.5, "titles": true,
		"elimination": true, "fixed_stip": "Elimination Chamber",
		"blurb": "Six wrestlers, staggered entry from pods, a steel chamber. Brutal, spectacular and very expensive to build.",
	},
	"War Games": {
		"group": "Spectacles", "sides": [4, 4], "quality": 2.0, "crowd": 6.0, "injury": 1.4, "wear": 1.3, "cost": 0.35, "titles": false,
		"elimination": false, "fixed_stip": "War Games",
		"blurb": "Two teams of four, two rings under one giant cage, staggered entry. The ultimate team blow-off.",
	},
}

## Stipulations (the rules). Fields:
##   quality/crowd - points added; injury/wear - multipliers; cost - extra production
##   cost (fraction of a show's production)
##   stats  - the attributes this rule tests; a wrestler's fit for it is blended
##            into how well they work the match (30%)
##   story  - a spectacle: it pays off hugely when it ends a storyline and falls
##            flat with no story behind it
##   sides_max / participants_max - how big a match it can handle
##   min_participants - it needs at least this many wrestlers
##   only_format - built into one format (not offered separately)
##   formats - offered ONLY for these formats (a crowd format must also list it in its own "stips")
##   no_title - it can't be for a title
##   requires - (phase 49) what a show must offer to justify the spectacle - see check_stipulation_allowed_for_show:
##              show_types (any of these show types will do), or_flagship / or_style / or_heat (other ways to qualify),
##              and_factions (ALSO needed: this many sides that are each one stable or tag team), refusal (the explanation)
const STIPULATIONS: Dictionary = {
	"Standard": {
		"quality": 0.0, "crowd": 0.0, "injury": 1.0, "wear": 1.0, "cost": 0.0, "story": false, "stats": {},
		"blurb": "Normal rules.",
	},
	"Elimination Rules": {
		"quality": 0.0, "crowd": 2.0, "injury": 1.0, "wear": 1.0, "cost": 0.0, "story": false, "min_participants": 3, "stats": {"stamina": 0.4, "work_rate": 0.3, "teamwork": 0.3},
		"blurb": "Wrestlers are eliminated one at a time; the last side standing wins.",
	},
	"No Disqualification": {
		"quality": 0.0, "crowd": 1.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "story": false, "stats": {"aggression": 0.4, "brawling": 0.3, "bravery": 0.3},
		"blurb": "Anything goes and nobody can be disqualified.",
	},
	"Street Fight": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.3, "wear": 1.2, "cost": 0.03, "story": false, "stats": {"hardcore": 0.4, "brawling": 0.3, "aggression": 0.3},
		"blurb": "A brawl through the arena, with weapons.",
	},
	"Hardcore": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.4, "wear": 1.2, "cost": 0.03, "story": false, "stats": {"hardcore": 0.5, "resilience": 0.25, "aggression": 0.25},
		"blurb": "Weapons, falls count anywhere, and plenty of blood.",
	},
	"Steel Cage": {
		"quality": 0.0, "crowd": 4.0, "injury": 1.3, "wear": 1.2, "cost": 0.15, "story": true, "participants_max": 6, "stats": {"brawling": 0.35, "strength": 0.2, "hardcore": 0.2, "resilience": 0.25},
		"blurb": "Locked in a steel cage. Best kept for ending a feud.",
	},
	"Hell in a Cell": {
		"quality": 0.0, "crowd": 8.0, "injury": 1.8, "wear": 1.5, "cost": 0.4, "story": true, "participants_max": 4, "stats": {"hardcore": 0.35, "resilience": 0.3, "bravery": 0.2, "brawling": 0.15},
		"requires": {"show_types": ["PPV", "Main Event"], "or_heat": 60,
			"refusal": "Hell in a Cell requires a PPV event or a high-heat storyline (60+ Heat) to justify the spectacle."},
		"blurb": "A towering roofed cage around the ring. The biggest feud-ender there is - and a big injury risk.",
	},
	"Ladder": {
		"quality": 0.0, "crowd": 4.0, "injury": 1.6, "wear": 1.3, "cost": 0.08, "story": false, "participants_max": 6, "stats": {"high_flying": 0.35, "balance": 0.2, "agility": 0.15, "aerial_ability": 0.15, "bravery": 0.15},
		"blurb": "Climb the ladder to win. High flyers shine.",
	},
	"Tables": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.3, "wear": 1.1, "cost": 0.03, "story": false, "participants_max": 6, "stats": {"hardcore": 0.3, "high_flying": 0.3, "powerhouse": 0.2, "bravery": 0.2},
		"blurb": "Put your opponent through a table to win.",
	},
	"TLC": {
		"quality": 0.0, "crowd": 7.0, "injury": 2.0, "wear": 1.5, "cost": 0.25, "story": false, "participants_max": 6, "stats": {"hardcore": 0.3, "high_flying": 0.3, "bravery": 0.2, "resilience": 0.2},
		"blurb": "Tables, Ladders and Chairs. Chaos, spectacle, and the highest injury risk of all.",
	},
	"Last Man Standing": {
		"quality": 0.0, "crowd": 4.0, "injury": 1.4, "wear": 1.4, "cost": 0.05, "story": true, "participants_max": 4, "stats": {"resilience": 0.4, "hardcore": 0.2, "stamina": 0.2, "bravery": 0.2},
		"blurb": "Win by leaving your opponent unable to answer a ten count.",
	},
	"I Quit": {
		"quality": 0.0, "crowd": 4.0, "injury": 1.3, "wear": 1.2, "cost": 0.03, "story": true, "sides_max": 2, "participants_max": 4, "stats": {"aggression": 0.3, "resilience": 0.3, "brawling": 0.2, "bravery": 0.2},
		"blurb": "Win when your opponent says the words. Personal.",
	},
	"Submission": {
		"quality": 1.0, "crowd": 0.0, "injury": 1.1, "wear": 1.0, "cost": 0.0, "story": false, "participants_max": 4, "stats": {"submission": 0.6, "technical": 0.25, "stamina": 0.15},
		"blurb": "The only way to win is by submission. Grapplers shine.",
	},
	"Iron Man": {
		# (Phase 74: "wear" was 2.0 before a match's length scaled its wear - the hour itself now does most of the damage; see MatchEngine.get_match_wear.)
		"quality": 2.0, "crowd": 1.0, "injury": 1.0, "wear": 1.2, "cost": 0.0, "story": false, "sides_max": 2, "participants_max": 4, "stats": {"stamina": 0.4, "technical": 0.3, "work_rate": 0.3},
		"blurb": "A one-hour time limit: most falls wins. A great workrate showcase that wears everyone out.",
	},
	"First Blood": {
		"quality": 0.0, "crowd": 2.0, "injury": 1.2, "wear": 1.0, "cost": 0.02, "story": false, "sides_max": 2, "participants_max": 4, "stats": {"brawling": 0.4, "hardcore": 0.3, "aggression": 0.3},
		"blurb": "The first to bleed loses.",
	},
	"Falls Count Anywhere": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.3, "wear": 1.2, "cost": 0.0, "story": false, "stats": {"hardcore": 0.35, "brawling": 0.3, "stamina": 0.2, "aggression": 0.15},
		"blurb": "Pinfalls count anywhere in the building.",
	},
	"Lumberjack": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.2, "wear": 1.0, "cost": 0.05, "story": false, "sides_max": 2, "participants_max": 4, "stats": {"brawling": 0.4, "aggression": 0.3, "strength": 0.3},
		"blurb": "The locker room surrounds the ring and throws anyone who escapes back in.",
	},
	"Casket": {
		"quality": 0.0, "crowd": 5.0, "injury": 1.3, "wear": 1.2, "cost": 0.1, "story": true, "sides_max": 2, "participants_max": 4, "stats": {"powerhouse": 0.4, "strength": 0.3, "brawling": 0.3},
		"blurb": "Put your opponent in the casket and close the lid.",
	},
	"Barbed Wire": {
		"quality": 0.0, "crowd": 5.0, "injury": 1.7, "wear": 1.3, "cost": 0.1, "story": true, "sides_max": 2, "participants_max": 4, "stats": {"hardcore": 0.45, "resilience": 0.3, "bravery": 0.25},
		"requires": {"show_types": ["PPV", "Main Event"], "or_style": "Hardcore",
			"refusal": "A Barbed Wire match needs a PPV or a Main Event show - or a Hardcore promotion whose fans expect that kind of violence."},
		"blurb": "Barbed wire on the ropes and the weapons. Grim.",
	},
	"Inferno": {
		"quality": 0.0, "crowd": 5.0, "injury": 1.5, "wear": 1.2, "cost": 0.15, "story": true, "sides_max": 2, "participants_max": 4, "stats": {"hardcore": 0.3, "bravery": 0.35, "aggression": 0.35},
		"requires": {"show_types": ["PPV", "Main Event"], "or_style": "Hardcore",
			"refusal": "An Inferno match needs a PPV or a Main Event show - or a Hardcore promotion whose fans expect that kind of spectacle."},
		"blurb": "The ring is surrounded by fire; set your opponent alight to win.",
	},
	"Strap": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.2, "wear": 1.1, "cost": 0.03, "story": false, "sides_max": 2, "participants_max": 4, "stats": {"brawling": 0.4, "aggression": 0.3, "stamina": 0.3},
		"blurb": "Tied together by a leather strap; touch all four corners to win.",
	},
	"Ambulance": {
		"quality": 0.0, "crowd": 3.0, "injury": 1.5, "wear": 1.2, "cost": 0.08, "story": true, "sides_max": 2, "participants_max": 4, "stats": {"hardcore": 0.4, "powerhouse": 0.3, "bravery": 0.3},
		"blurb": "Put your opponent in the ambulance and close the doors.",
	},
	"Mask vs. Hair": {
		"quality": 0.0, "crowd": 5.0, "injury": 1.2, "wear": 1.1, "cost": 0.05, "story": true, "sides_max": 2, "participants_max": 2, "stats": {"aggression": 0.3, "bravery": 0.3, "star_power": 0.2, "brawling": 0.2},
		"blurb": "A masked wrestler puts the mask on the line against a rival's hair: the loser unmasks or has their head shaved. One of them must be masked. Made for ending a Mask vs. Hair storyline.",
	},
	"Hair vs. Hair": {
		"quality": 2.0, "crowd": 6.0, "injury": 1.1, "wear": 1.2, "cost": 0.1, "story": true, "sides_max": 2, "participants_max": 2, "min_participants": 2, "stats": {"aggression": 0.3, "bravery": 0.3, "star_power": 0.2, "brawling": 0.2},
		"blurb": "Both wrestlers put their hair on the line: the loser has their head shaved in the ring, and it takes months to grow back. Both need hair to lose, and it must end cleanly.",
	},
	# (Phase 84) A novelty match: women only (only_female), and only those who have agreed to it (Wrestler boundary "bra_and_panties" -
	# never forceable, see ABSOLUTE_BOUNDARIES). It ends only when someone is "Stripped / Disrobed" (STRIPPED_FINISH).
	"Bra & Panties": {
		"quality": -4.0, "crowd": 6.0, "injury": 0.5, "wear": 0.6, "cost": 0.01, "story": true, "only_female": true, "no_title": true,
		"sides_max": 2, "participants_max": 4, "stats": {"charisma": 0.4, "flair": 0.3, "agility": 0.3},
		"blurb": "A novelty match from wrestling's raunchier era: strip your opponent down to their underwear to win. Women only, and only those who have agreed to work one. Casual viewers tune in; families and sponsors don't like it.",
	},
	"Briefcase Ladder": {
		"quality": 4.0, "crowd": 10.0, "injury": 1.8, "wear": 1.6, "cost": 0.35, "story": true, "no_title": true,
		"formats": ["Triple Threat", "Fatal Four-Way", "Five-Way", "Six-Way", "Battle Royal"],
		"stats": {"high_flying": 0.35, "balance": 0.2, "agility": 0.15, "aerial_ability": 0.15, "bravery": 0.15},
		"blurb": "A briefcase hangs above the ring; whoever climbs up and pulls it down wins a guaranteed title shot (at one title, or any singles championship), to be cashed in any time within a year - even straight after a title match. The match itself can't be for a title, and it ends cleanly: someone has to climb.",
	},
	"Elimination Chamber": {
		"quality": 0.0, "crowd": 0.0, "injury": 1.0, "wear": 1.0, "cost": 0.0, "story": false, "only_format": "Elimination Chamber",
		"requires": {"show_types": ["PPV"], "or_flagship": true,
			"refusal": "The Elimination Chamber is only built for a PPV or a flagship event."},
		"stats": {"resilience": 0.35, "stamina": 0.3, "bravery": 0.2, "hardcore": 0.15},
		"blurb": "The chamber's own rules.",
	},
	"War Games": {
		"quality": 0.0, "crowd": 0.0, "injury": 1.0, "wear": 1.0, "cost": 0.0, "story": true, "only_format": "War Games",
		"requires": {"show_types": ["PPV"], "and_factions": 2,
			"refusal": "War Games needs a PPV and two stables or tag teams - one on each side - to go to war."},
		"stats": {"brawling": 0.3, "stamina": 0.25, "teamwork": 0.25, "resilience": 0.2},
		"blurb": "War Games rules.",
	},
}

## DIRECTIVES - the road agent's instructions for how a match is worked. Fields (all optional except blurb):
##   quality/crowd - points added (0-100 scale, before it becomes stars); injury/wear - multipliers
##   quality_cap/crowd_cap - the most stars the match can rate on that measure
##   loser_wear_factor - the losing side's wear is multiplied by this as well
##   min_minutes/max_minutes/default_minutes - the length is held inside this range
##   sides - the number of sides the format must have; no_title - can't be for a title
##   light - a filler: it counts for little towards the show's star rating (only when nothing else on the card does)
const DEFAULT_DIRECTIVE: String = "Standard"
const DIRECTIVES: Dictionary = {
	"Standard": {
		"quality": 0.0, "crowd": 0.0, "injury": 1.0, "wear": 1.0,
		"blurb": "Work the match as the wrestlers see fit.",
	},
	"Work Safe": {
		"quality": 0.0, "crowd": 0.0, "injury": 0.5, "wear": 0.7, "quality_cap": 3.5,
		"blurb": "A measured, protective pace designed to preserve worker health and prevent injuries, at the expense of match intensity.",
	},
	"Steal the Show": {
		"quality": 8.0, "crowd": 4.0, "injury": 1.6, "wear": 1.5,
		"blurb": "Workers are instructed to go all out and push the pace. Dramatically increases physical wear and injury risk; tired workers will struggle.",
	},
	"Squash": {
		"quality": 0.0, "crowd": 0.0, "injury": 0.5, "wear": 0.5, "loser_wear_factor": 0.5, "quality_cap": 2.0, "crowd_cap": 3.0,
		"min_minutes": 2, "max_minutes": 4, "default_minutes": 3, "sides": 2, "no_title": true, "light": true,
		"blurb": "A dominant, rapid blowout designed to showcase the victor's power at the expense of the opponent.",
	},
	"Cool-Down": {
		"quality": 0.0, "crowd": 0.0, "injury": 0.4, "wear": 0.5, "quality_cap": 2.5, "crowd_cap": 2.0, "no_title": true, "light": true,
		"blurb": "A low-intensity breather to give the crowd an emotional rest between major bouts.",
	},
}
## What a non-clean finish (or a protected one) means, for the player - see describe_effects.
const PROTECTED_FINISH_TEXT: String = "Protects the loser's standing and credibility, though fans may feel cheated if there is no narrative justification."

## FINISHES - how a match ends. The winner is always the one you book (a work); this is HOW they win. Fields:
##   clean - a proper win. A non-clean finish PROTECTS the loser (smaller popularity, momentum and credibility penalties) and gives the winner less,
##           and costs the match's overall rating `penalty` stars unless it is tied to an active storyline.
##   title - whether a title changes hands on it (a disqualification or a count-out never takes the title).
##   verb - what the result reads like: "A defeated B <verb>".
const DEFAULT_FINISH: String = "Clean Pinfall"
## A Time-Limit Draw needs at least this many minutes booked (see validate() and the Match Builder).
const DRAW_MIN_MINUTES: int = 15
const FINISHES: Dictionary = {
	"Clean Pinfall": {
		"clean": true, "title": true, "penalty": 0.0, "verb": "",
		"blurb": "A clean win: one, two, three.",
	},
	"Submission": {
		"clean": true, "title": true, "penalty": 0.0, "verb": "by submission",
		"blurb": "The loser taps out.",
	},
	"Count-Out": {
		"clean": false, "title": false, "penalty": 0.5, "verb": "by count-out",
		"blurb": "The loser is counted out. They are protected, but a title never changes hands on a count-out.",
	},
	"Disqualification": {
		"clean": false, "title": false, "penalty": 0.5, "verb": "by disqualification",
		"blurb": "The loser is disqualified. They are protected, but a title never changes hands on a disqualification.",
	},
	"Interference / Screwjob": {
		"clean": false, "title": true, "penalty": 0.25, "verb": "after outside interference",
		"blurb": "Someone gets involved and the result is a shock. The loser is protected, and the title can change hands. Pays off in a storyline.",
	},
	"Time-Limit Draw": {
		"clean": true, "title": false, "penalty": 0.0, "verb": "", "draw": true,
		"blurb": "The bell rings on the time limit with neither wrestler beaten: both keep their popularity and momentum exactly as they were, a title stays with the champion, and it needs at least %d minutes. A tired team disappoints a crowd expecting a finish." % DRAW_MIN_MINUTES,
	},
	# (Phase 78) Three more dirty finishes - see DISTRACTION / BACKFIRE / COMMENTARY_DISTRACTION below. "pin": it ends on a pinfall, so a
	# stipulation that can't be won by pinfall rules it out; "caused_by": someone outside the match sets it off (the match's "distractor");
	# "commentary": it needs a guest commentator.
	"Distraction / Roll-up": {
		"clean": false, "title": true, "penalty": 0.25, "verb": "with a roll-up", "pin": true, "caused_by": true,
		"blurb": "Someone at ringside distracts the loser and the winner rolls them up. The loser is barely hurt by it - and a feud behind it burns hotter.",
	},
	"Backfired Interference": {
		"clean": false, "title": true, "penalty": 0.25, "verb": "after an interference backfired", "caused_by": true,
		"blurb": "An ally tries to help the loser and it goes wrong - a stray chair shot, a weapon intercepted. The loser is protected, the winner gets a huge win, and the ally and the loser fall out.",
	},
	"Commentary Distraction": {
		"clean": false, "title": true, "penalty": 0.25, "verb": "after a distraction at the commentary desk", "pin": true, "commentary": true,
		"blurb": "The loser goes after the guest commentator and pays for it with a surprise pin. Needs a guest commentator on the match.",
	},
	# (Phase 111) The match is thrown out: nobody wins (it is a "draw" to the rules - no winner, nobody beaten, a title stays put - but not a
	# time limit, so it has no minimum length and doesn't tire anyone out). Tied to a storyline it pours fuel on it; without one, the fans
	# feel short-changed (MatchEngine).
	"No Contest": {
		"clean": false, "title": false, "penalty": 0.5, "verb": "", "draw": true, "no_contest": true,
		"blurb": "The match breaks down - a brawl, a run-in, a mass melee - and the referee throws it out. Nobody wins. Inside a storyline it heats the feud up; without one, the crowd feels cheated.",
	},
	# (Phase 84) The only way a Bra & Panties match ends ("only_stip": offered for nothing else).
	"Stripped / Disrobed": {
		"clean": true, "title": false, "penalty": 0.0, "verb": "by stripping them to their ring gear", "only_stip": "Bra & Panties",
		"blurb": "The first to strip her opponent down to her underwear wins.",
	},
}
## (Phase 84) The Bra & Panties stipulation and its finish.
const BRA_AND_PANTIES: String = "Bra & Panties"
const STRIPPED_FINISH: String = "Stripped / Disrobed"
## (Phase 84) Which stipulations test which worker boundaries (Wrestler.BOUNDARY_KEYS - see check_boundaries). Hair and mask wagers are
## handled by name (Hair vs. Hair; Mask vs. Hair - the mask for the masked, the hair for the rest).
const BLADE_STIPS: Array[String] = ["First Blood", "Barbed Wire"]
const HARDCORE_BOUNDARY_STIPS: Array[String] = ["Hardcore", "Barbed Wire", "Inferno", "Casket", "Hell in a Cell"]
const HIGH_RISK_STIPS: Array[String] = ["Ladder", "TLC", "Briefcase Ladder", "Hell in a Cell", "Elimination Chamber"]
## Boundaries a booker can never override: a match that crosses one can't be booked at all.
const ABSOLUTE_BOUNDARIES: Array[String] = ["bra_and_panties"]
const INTERFERENCE: String = "Interference / Screwjob"
## (Phase 111) The thrown-out finish (see FINISHES).
const NO_CONTEST: String = "No Contest"
const TIME_LIMIT_DRAW: String = "Time-Limit Draw"
## (Phase 78) The new dirty finishes. A named "distractor" (the match's "Caused By") is optional: an unnamed distraction is inferred from the
## loser's storyline rivals at the event (see MatchEngine._resolve_distractor).
const DISTRACTION: String = "Distraction / Roll-up"
const BACKFIRE: String = "Backfired Interference"
const COMMENTARY_DISTRACTION: String = "Commentary Distraction"
## Finishes that, tied to an active storyline, intensify it (Storylines.record_match_sides - DIRTY_FINISH_HEAT_MIN-MAX extra heat).
const FEUD_FINISHES: Array[String] = ["Distraction / Roll-up", "Backfired Interference", "Commentary Distraction"]
## Stipulations that can't be won by pinfall (a "pin" finish is impossible under them).
const NO_PIN_STIPS: Array[String] = ["Ladder", "Tables", "TLC", "Last Man Standing", "Casket", "Ambulance", "Inferno", "First Blood", "Strap", "I Quit", "Submission", "Bra & Panties"]
## Stipulations that change which finishes make sense: `block` are impossible, `only` are the only ones that can end it. (Every finish is fine
## under Standard rules; a multi-way can't end by DQ or count-out at all - see get_allowed_finishes.)
const STIP_FINISH_RULES: Dictionary = {
	"No Disqualification": {"block": ["Disqualification", "Count-Out"]},
	"Street Fight": {"block": ["Disqualification", "Count-Out"]},
	"Hardcore": {"block": ["Disqualification", "Count-Out"]},
	"Steel Cage": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
	"Hell in a Cell": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
	"Ladder": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Tables": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"TLC": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Last Man Standing": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"I Quit": {"only": ["Submission", "Interference / Screwjob"]},
	"Falls Count Anywhere": {"block": ["Disqualification", "Count-Out"]},
	"Casket": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Ambulance": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Barbed Wire": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
	"Inferno": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"First Blood": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Strap": {"block": ["Disqualification", "Count-Out", "Submission", "Time-Limit Draw"]},
	"Lumberjack": {"block": ["Count-Out"]},
	"Submission": {"only": ["Submission"]},
	"Mask vs. Hair": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
	"Hair vs. Hair": {"only": ["Clean Pinfall", "Submission"]},
	"Bra & Panties": {"only": ["Stripped / Disrobed"]},
	# (The "clean pinfall" of a ladder match is the climb.)
	"Briefcase Ladder": {"only": ["Clean Pinfall"]},
	"Elimination Chamber": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
	"War Games": {"block": ["Disqualification", "Count-Out", "Time-Limit Draw"]},
}

## How many recent shows' worth of use makes a stipulation stale.
const NOVELTY_WINDOW_DAYS: int = 60
const NOVELTY_LOSS_PER_USE: float = 0.25
const NOVELTY_FLOOR: float = 0.3
## Crowd factor for a spectacle (story) stipulation by how much story is behind it.
const STORY_PAYOFF_FACTOR: float = 1.5
const STORY_ANY_FACTOR: float = 1.0
const STORY_NONE_FACTOR: float = 0.5
## ...and for a non-spectacle stipulation.
const PLAIN_STORY_FACTOR: float = 1.1
const PLAIN_NO_STORY_FACTOR: float = 0.9


# --- Looking things up ------------------------------------------------------------------

static func get_format(format_name: String) -> Dictionary:
	return FORMATS.get(format_name, FORMATS["Singles"])


static func get_stip(stip_name: String) -> Dictionary:
	return STIPULATIONS.get(stip_name, STIPULATIONS["Standard"])


## True for free-for-all formats where you pick a crowd of individuals (Battle Royal ...).
static func is_royal(format_name: String) -> bool:
	return get_format(format_name).has("royal")


## The format a match's usual running time is looked up under (see Shows.get_default_match_minutes): its own name, or its "length_as"
## (a Mixed Tag Team runs like a Tag Team).
static func get_length_format(format_name: String) -> String:
	return String(get_format(format_name).get("length_as", format_name))


## Format names in display order.
static func get_format_names() -> Array[String]:
	var names: Array[String] = []
	for format_name in FORMATS:
		names.append(format_name)
	return names


## The stipulations this format allows, in display order.
static func get_allowed_stips(format_name: String) -> Array[String]:
	var format: Dictionary = get_format(format_name)
	var allowed: Array[String] = []
	if format.has("fixed_stip"):
		allowed.append(format["fixed_stip"])
		return allowed
	for stip_name in STIPULATIONS:
		if STIPULATIONS[stip_name].has("only_format"):
			continue
		if STIPULATIONS[stip_name].has("formats") and not STIPULATIONS[stip_name]["formats"].has(format_name):
			continue
		if format.has("stips") and not format["stips"].has(stip_name):
			continue
		if _stip_fits_shape(stip_name, format):
			allowed.append(stip_name)
	return allowed


## Is this show big enough for the stipulation (phase 49 - its "requires")? "" if so (or it has no prerequisites, or there is no show to
## judge), otherwise the stipulation's refusal. `match_sides` (arrays of wrestler names) is used for the storyline-heat route and to count
## the factions War Games needs.
## (Phase 111) A branded show also refuses a stipulation its brand has switched off (Brand.banned_stipulations - the Brands screen).
static func check_stipulation_allowed_for_show(stip_name: String, show: Show, match_sides: Array) -> String:
	if show != null and Brands.is_branded(show):
		var brand: Brand = Brands.get_brand(show.brand)
		if brand != null and brand.banned_stipulations.has(stip_name):
			return "%s doesn't do %s matches (its match rules on the Brands screen)." % [brand.brand_name, stip_name]
	var needs: Dictionary = get_stip(stip_name).get("requires", {})
	if needs.is_empty() or show == null:
		return ""
	var ok: bool = Array(needs.get("show_types", [])).has(show.show_type)
	if not ok and bool(needs.get("or_flagship", false)) and show.is_flagship:
		ok = true
	if not ok and needs.has("or_style") and GameState.promotion != null and GameState.promotion.style == String(needs["or_style"]):
		ok = true
	if not ok and needs.has("or_heat"):
		for story in Storylines.find_related_sides(match_sides):
			if story.heat >= int(needs["or_heat"]):
				ok = true
	if ok and needs.has("and_factions") and _count_faction_sides(match_sides) < int(needs["and_factions"]):
		ok = false
	return "" if ok else String(needs["refusal"])


## How many sides are each made up entirely of one stable or tag team (a different one per side).
static func _count_faction_sides(match_sides: Array) -> int:
	var used: Array[Faction] = []
	for side in match_sides:
		if side.is_empty():
			continue
		for faction in GameState.factions:
			if used.has(faction):
				continue
			var everyone_in: bool = true
			for wrestler_name in side:
				if not faction.members.has(wrestler_name):
					everyone_in = false
					break
			if everyone_in:
				used.append(faction)
				break
	return used.size()


## Can this stipulation handle a format's number of sides and wrestlers?
static func _stip_fits_shape(stip_name: String, format: Dictionary) -> bool:
	var stip: Dictionary = STIPULATIONS[stip_name]
	var side_count: int = 0
	var total: int = 0
	if format.has("royal"):
		side_count = int(format["royal"]["max"])
		total = int(format["royal"]["max"])
	else:
		side_count = format["sides"].size()
		for size in format["sides"]:
			total += int(size)
	if stip.has("sides_max") and side_count > int(stip["sides_max"]):
		return false
	if stip.has("participants_max") and total > int(stip["participants_max"]):
		return false
	if stip.has("min_participants"):
		var most: int = int(format["royal"]["max"]) if format.has("royal") else total
		if most < int(stip["min_participants"]):
			return false
	return true


static func get_directive(directive_name: String) -> Dictionary:
	return DIRECTIVES.get(directive_name, DIRECTIVES[DEFAULT_DIRECTIVE])


static func get_finish(finish_name: String) -> Dictionary:
	return FINISHES.get(finish_name, FINISHES[DEFAULT_FINISH])


## A clean win (pinfall or submission): the loser takes the full loss.
static func is_clean_finish(finish_name: String) -> bool:
	return bool(get_finish(finish_name)["clean"])


## A Time-Limit Draw: nobody is beaten, so there is no winner or loser to reward or protect (see MatchEngine.book).
static func is_draw_finish(finish_name: String) -> bool:
	return bool(get_finish(finish_name).get("draw", false))


static func is_draw(match_data: Dictionary) -> bool:
	return is_draw_finish(get_match_finish(match_data))


## Whether a title changes hands when the challenger wins this way (a DQ or count-out never takes the belt).
static func finish_changes_title(finish_name: String) -> bool:
	return bool(get_finish(finish_name)["title"])


## The directives this match type can be worked under: a squash needs exactly two sides (and no crowd match).
static func get_allowed_directives(format_name: String) -> Array[String]:
	var format: Dictionary = get_format(format_name)
	var allowed: Array[String] = []
	for directive_name in DIRECTIVES:
		var info: Dictionary = DIRECTIVES[directive_name]
		if info.has("sides") and (format.has("royal") or format["sides"].size() != int(info["sides"])):
			continue
		if format.has("royal") and (bool(info.get("no_title", false)) or directive_name == "Squash"):
			continue
		allowed.append(directive_name)
	return allowed


## The ways this match can end: a crowd match ends by elimination (Clean only), a match of more than two sides can't end by DQ or count-out,
## and some stipulations rule finishes out (see STIP_FINISH_RULES).
static func get_allowed_finishes(format_name: String, stip_name: String) -> Array[String]:
	var format: Dictionary = get_format(format_name)
	var allowed: Array[String] = []
	if format.has("royal"):
		allowed.append(DEFAULT_FINISH)
		return allowed
	var rules: Dictionary = STIP_FINISH_RULES.get(stip_name, {})
	for finish_name in FINISHES:
		if format["sides"].size() > 2 and (finish_name == "Disqualification" or finish_name == "Count-Out" or finish_name == "Time-Limit Draw"):
			continue
		if rules.has("block") and rules["block"].has(finish_name):
			continue
		if rules.has("only") and not rules["only"].has(finish_name):
			continue
		# (Phase 78) A roll-up or a surprise pin needs a match that can end in a pinfall.
		if bool(FINISHES[finish_name].get("pin", false)) and NO_PIN_STIPS.has(stip_name):
			continue
		# (Phase 84) A finish that belongs to one stipulation (Stripped / Disrobed) is offered for nothing else.
		if FINISHES[finish_name].has("only_stip") and String(FINISHES[finish_name]["only_stip"]) != stip_name:
			continue
		allowed.append(finish_name)
	return allowed


## (Phase 78) Does this finish have someone outside the match set it off ("Caused By" - the match's "distractor")?
static func finish_has_cause(finish_name: String) -> bool:
	return bool(get_finish(finish_name).get("caused_by", false))


## (Phase 78) Does this finish need a guest commentator on the match?
static func finish_needs_commentator(finish_name: String) -> bool:
	return bool(get_finish(finish_name).get("commentary", false))


## (Phase 78) Can this wrestler sit in on commentary (or cause a distraction) tonight: on the roster and in the building - injured, resting
## or written off doesn't matter at the desk, but walked out, suspended or repackaging does. "" or why not.
static func check_outsider(wrestler_name: String, match_data: Dictionary, role: String) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null:
		return "%s isn't on your roster." % wrestler_name
	if get_participants(match_data).has(wrestler_name):
		return "%s is in the match and can't also be the %s." % [wrestler_name, role]
	if Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w):
		return "%s isn't available to be the %s." % [wrestler_name, role]
	return ""


# --- Special guest referees (phase 85) ---------------------------------------------------------

## The staff roles that can be a match's guest referee (besides any available wrestler not in the match).
const GUEST_REF_ROLES: Array[String] = ["Referee", "Manager", "Road Agent"]
## "ref_bias" values: -1 favours side 1, 1 favours side 2, 0 impartial. No key at all = "their own leanings" (inferred when run).
const REF_BIAS_SIDE_1: int = -1
const REF_BIAS_NEUTRAL: int = 0
const REF_BIAS_SIDE_2: int = 1


static func get_guest_referee(match_data: Dictionary) -> String:
	return String(match_data.get("guest_referee", ""))


static func has_guest_referee(match_data: Dictionary) -> bool:
	return get_guest_referee(match_data) != ""


## The booked bias (-1 side 1, 0 neutral, 1 side 2); 0 when none is booked (see MatchEngine._resolve_ref_bias for the inferred one).
static func get_referee_bias(match_data: Dictionary) -> int:
	return clampi(int(match_data.get("ref_bias", REF_BIAS_NEUTRAL)), -1, 1)


## The side index (0 or 1) a bias favours, or -1 for none.
static func bias_to_side(bias: int) -> int:
	return 0 if bias == REF_BIAS_SIDE_1 else (1 if bias == REF_BIAS_SIDE_2 else -1)


## The staff member called `staff_name` who could referee (GUEST_REF_ROLES), or null.
static func find_ref_staff(staff_name: String) -> StaffMember:
	for member in Staff.get_staff():
		if member.staff_name == staff_name and GUEST_REF_ROLES.has(member.role):
			return member
	return null


## "" if `ref_name` can be this match's guest referee, or why not: a wrestler must be on the roster, not in the match and available (not
## walked out, suspended or repackaging - check_outsider); a staff member must hold one of GUEST_REF_ROLES. A bias needs a two-sided match.
## (Another brand's wrestler is the show's call - Brands.check_card, in the Match Builder.)
static func check_guest_referee(ref_name: String, match_data: Dictionary) -> String:
	if GameState.get_wrestler_by_name(ref_name) != null:
		return check_outsider(ref_name, match_data, "guest referee")
	if find_ref_staff(ref_name) != null:
		return ""
	return "%s can't referee: pick an available wrestler or a %s on staff." % [ref_name, "/".join(PackedStringArray(GUEST_REF_ROLES))]


## The team sizes a format asks for: [2, 2], or [] for a free-for-all (royal).
static func get_side_sizes(format_name: String) -> Array:
	return get_format(format_name).get("sides", [])


## What the rules do, for the picker - in booker's-intuition terms, never the numbers behind them (no points, multipliers or star caps: the
## player books by feel, not by spreadsheet). The directive's and a non-clean finish's narrative, then what the format and stipulation add.
static func describe_effects(format_name: String, stip_name: String, directive_name: String = DEFAULT_DIRECTIVE, finish_name: String = DEFAULT_FINISH) -> String:
	var format: Dictionary = get_format(format_name)
	var stip: Dictionary = get_stip(stip_name)
	var directive: Dictionary = get_directive(directive_name)
	var finish: Dictionary = get_finish(finish_name)
	var sentences: Array[String] = []
	if directive_name != DEFAULT_DIRECTIVE:
		sentences.append(String(directive["blurb"]))
	if not bool(finish["clean"]):
		sentences.append(PROTECTED_FINISH_TEXT)
	# The format and stipulation themselves (the directive has spoken for its own share above).
	var parts: Array[String] = []
	var crowd: float = float(format["crowd"]) + float(stip["crowd"])
	if crowd >= 5.0:
		parts.append("the crowd will be firmly invested")
	elif crowd > 0.0:
		parts.append("the crowd will be a little more invested")
	elif crowd < 0.0:
		parts.append("a harder sell to the crowd")
	var quality: float = float(format["quality"]) + float(stip["quality"])
	if quality >= 5.0:
		parts.append("gives the workers room to put on a standout match")
	elif quality > 0.0:
		parts.append("helps the workers put on a better match")
	elif quality < 0.0:
		parts.append("makes a good match harder to put together")
	var injury: float = float(format["injury"]) * float(stip["injury"])
	if injury >= 1.4:
		parts.append("a real danger to the workers' health")
	elif injury > 1.05:
		parts.append("riskier than usual for the workers")
	elif injury < 0.95:
		parts.append("easier on the workers' bodies")
	var cost: float = float(format["cost"]) + float(stip["cost"])
	if cost >= 0.25:
		parts.append("expensive to stage")
	elif cost > 0.0:
		parts.append("costs a little extra to stage")
	if not parts.is_empty():
		var line: String = ", ".join(parts)
		sentences.append(line.left(1).to_upper() + line.substr(1) + ".")
	return " ".join(sentences) if not sentences.is_empty() else "Nothing out of the ordinary."


# --- Making and reading matches -------------------------------------------------------------

## A new booked match. `sides` is an Array of Arrays of wrestler names.
## `minutes` 0 means "the usual length for this format" (see Shows).
static func make(format_name: String, stip_name: String, sides: Array, winner_side: int, title_name: String = "", minutes: int = 0, directive: String = DEFAULT_DIRECTIVE, finish: String = "", interferer: String = "", protect_finish: bool = false, fall_by: String = "") -> Dictionary:
	# No finish asked for: the usual one for this match (a clean win, or a submission where that is the only way it can end).
	if finish == "":
		finish = get_default_finish(format_name, stip_name)
	var stored_sides: Array = []
	for side in sides:
		stored_sides.append(Array(side).duplicate())
	var length: int = minutes if minutes > 0 else Shows.get_default_match_minutes(get_length_format(format_name), title_name != "")
	var directive_info: Dictionary = get_directive(directive)
	# A squash is over in 2 to 4 minutes, however long the format usually runs.
	if directive_info.has("min_minutes"):
		length = clampi(minutes if minutes > 0 else int(directive_info["default_minutes"]), int(directive_info["min_minutes"]), int(directive_info["max_minutes"]))
	return {
		"type": format_name,
		"stipulation": stip_name,
		"sides": stored_sides,
		"winner_side": winner_side,
		"is_title_match": title_name != "",
		"title_name": title_name,
		"minutes": length,
		"directive": directive,
		"finish": finish,
		"interferer": interferer,
		"protect_finish": protect_finish,
		"fall_by": fall_by,
		"result": "",
	}


## A match with three or more sides that isn't a crowd match (a Triple Threat, a Fatal Four-Way, a Triple Threat Tag): only ONE loser is pinned or submitted.
static func is_multi_way(match_data: Dictionary) -> bool:
	return not is_royal(String(match_data["type"])) and match_data["sides"].size() >= 3


## Who took the fall in a multi-way match (the wrestler who was pinned or submitted): the booked `fall_by` if that is a loser, else the first wrestler of the first
## losing side. "" for any other match (in a match of two sides the loser is the one who took it).
static func get_fall_by(match_data: Dictionary) -> String:
	if not is_multi_way(match_data):
		return ""
	var winner_side: int = int(match_data["winner_side"])
	var booked: String = String(match_data.get("fall_by", ""))
	for i in range(match_data["sides"].size()):
		if booked != "" and i != winner_side and match_data["sides"][i].has(booked):
			return booked
	for i in range(match_data["sides"].size()):
		if i != winner_side and not match_data["sides"][i].is_empty():
			return String(match_data["sides"][i][0])
	return ""


## The losers of a multi-way match who were NOT pinned: they were never beaten, and can say so (see MatchEngine.book).
static func get_unpinned(match_data: Dictionary) -> Array[String]:
	var found: Array[String] = []
	if not is_multi_way(match_data):
		return found
	var fall_by: String = get_fall_by(match_data)
	for i in range(match_data["sides"].size()):
		if i == int(match_data["winner_side"]):
			continue
		for wrestler_name in match_data["sides"][i]:
			if wrestler_name != fall_by:
				found.append(wrestler_name)
	return found


## The directive a booked match is worked under (older matches without the key are Standard).
static func get_match_directive(match_data: Dictionary) -> String:
	return String(match_data.get("directive", DEFAULT_DIRECTIVE))


## How a booked match ends (older matches without the key end the usual way: see get_default_finish).
static func get_match_finish(match_data: Dictionary) -> String:
	var finish: String = String(match_data.get("finish", ""))
	if finish != "":
		return finish
	if match_data.has("type") and match_data.has("stipulation"):
		return get_default_finish(String(match_data["type"]), String(match_data["stipulation"]))
	return DEFAULT_FINISH


## The ending a match has unless you pick another: a clean pinfall, or the first allowed finish where a pinfall isn't possible (a Submission or I Quit match).
static func get_default_finish(format_name: String, stip_name: String) -> String:
	var allowed: Array[String] = get_allowed_finishes(format_name, stip_name)
	if allowed.is_empty() or allowed.has(DEFAULT_FINISH):
		return DEFAULT_FINISH
	return allowed[0]


## A plain 1v1 (the old style of match).
static func make_singles(name_a: String, name_b: String, winner_name: String, title_name: String = "") -> Dictionary:
	return make("Singles", "Standard", [[name_a], [name_b]], 0 if winner_name == name_a else 1, title_name)


## Everyone in the match, side by side.
static func get_participants(match_data: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for side in match_data["sides"]:
		for wrestler_name in side:
			names.append(wrestler_name)
	return names


static func get_winning_side(match_data: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for wrestler_name in match_data["sides"][int(match_data["winner_side"])]:
		names.append(wrestler_name)
	return names


## "A", "A & B", "A, B & C" - as the fans know them: given real names, it shows their ring names (see Personas).
static func join_names(names: Array) -> String:
	if names.is_empty():
		return ""
	var shown: Array[String] = Personas.display_list(names)
	if shown.size() == 1:
		return shown[0]
	var head: Array = shown.slice(0, shown.size() - 1)
	return "%s & %s" % [", ".join(head), shown[-1]]


## A side as text, using the team's name when the side is exactly a tag team / stable.
static func describe_side(side: Array) -> String:
	var faction: Faction = Factions.find_exact(side)
	if faction != null and side.size() > 1:
		return "%s (%s)" % [faction.faction_name, join_names(side)] if side.size() > 2 else faction.faction_name
	return join_names(side)


## The whole match as text: "A & B vs C & D", "A vs B vs C", or for a crowd
## "Battle Royal (14 entrants)".
static func describe_match(match_data: Dictionary) -> String:
	if is_royal(match_data["type"]):
		return "%s (%d entrants)" % [match_data["type"], get_participants(match_data).size()]
	var texts: Array[String] = []
	for side in match_data["sides"]:
		texts.append(join_names(side))
	return " vs ".join(texts)


# --- Worker boundaries (phase 84) ---------------------------------------------------------------

## The boundaries a match as booked asks of its workers, as [{"wrestler", "key", "absolute", "text"}] - one per worker and boundary they
## refuse (Wrestler.will_do). `sides` are name lists; `winner_side` -1 for a draw. What is asked (see the *_STIPS lists):
## blade / hardcore / high_risk by stipulation; hair (Hair vs. Hair, and the unmasked in Mask vs. Hair) and mask (the masked in Mask vs.
## Hair); intergender whenever men and women share the ring; squash of the losers of a Squash; job of the losers of a clean, unprotected
## finish with no storyline behind it; bra_and_panties of everyone in a Bra & Panties match.
static func find_boundary_breaches(stip_name: String, directive_name: String, finish_name: String, sides: Array, winner_side: int) -> Array[Dictionary]:
	var breaches: Array[Dictionary] = []
	var people: Array[Wrestler] = []
	var losers: Array[String] = []
	var men: bool = false
	var women: bool = false
	for i in range(sides.size()):
		for name_text in sides[i]:
			var w: Wrestler = GameState.get_wrestler_by_name(String(name_text))
			if w == null:
				continue
			people.append(w)
			if w.is_female():
				women = true
			else:
				men = true
			if winner_side >= 0 and i != winner_side:
				losers.append(w.wrestler_name)
	var draw: bool = is_draw_finish(finish_name) or winner_side < 0
	var unbuilt: bool = Storylines.find_related_sides(sides).is_empty()
	for w in people:
		var asked: Array[String] = []
		if BLADE_STIPS.has(stip_name):
			asked.append("blade")
		if HARDCORE_BOUNDARY_STIPS.has(stip_name):
			asked.append("hardcore")
		if HIGH_RISK_STIPS.has(stip_name):
			asked.append("high_risk")
		if stip_name == "Hair vs. Hair" or (stip_name == "Mask vs. Hair" and not w.masked):
			asked.append("hair")
		if stip_name == "Mask vs. Hair" and w.masked:
			asked.append("mask")
		if men and women:
			asked.append("intergender")
		if stip_name == BRA_AND_PANTIES:
			asked.append("bra_and_panties")
		if not draw and losers.has(w.wrestler_name):
			if directive_name == "Squash":
				asked.append("squash")
			elif is_clean_finish(finish_name) and unbuilt and sides.size() == 2:
				asked.append("job")
		for key in asked:
			if not w.will_do(key):
				breaches.append({"wrestler": w.wrestler_name, "key": key, "absolute": ABSOLUTE_BOUNDARIES.has(key),
					"text": "%s refuses to take part: will not %s." % [Personas.display_of(w), Wrestler.BOUNDARY_ACTIONS[key]]})
	return breaches


## The boundary breaches of a booked match (see find_boundary_breaches).
static func check_boundaries(match_data: Dictionary) -> Array[Dictionary]:
	var winner_side: int = -1 if is_draw(match_data) else int(match_data.get("winner_side", -1))
	var breaches: Array[Dictionary] = find_boundary_breaches(String(match_data.get("stipulation", "Standard")), get_match_directive(match_data),
		get_match_finish(match_data), match_data.get("sides", []), winner_side)
	# A tournament bout is a sporting loss, never a "job".
	if not is_tournament_match(match_data):
		return breaches
	var kept: Array[Dictionary] = []
	for breach in breaches:
		if String(breach["key"]) != "job":
			kept.append(breach)
	return kept


## The boundaries a stipulation asks of everyone in it (for the worker picker's badges): blade / hardcore / high_risk / hair / mask /
## bra_and_panties - not the ones that depend on who wins or who else is in the ring.
static func get_stip_boundaries(stip_name: String) -> Array[String]:
	var keys: Array[String] = []
	if BLADE_STIPS.has(stip_name):
		keys.append("blade")
	if HARDCORE_BOUNDARY_STIPS.has(stip_name):
		keys.append("hardcore")
	if HIGH_RISK_STIPS.has(stip_name):
		keys.append("high_risk")
	if stip_name == "Hair vs. Hair":
		keys.append("hair")
	if stip_name == "Mask vs. Hair":
		keys.append("mask")
	if stip_name == BRA_AND_PANTIES:
		keys.append("bra_and_panties")
	return keys


# --- Rules ------------------------------------------------------------------------------------

## Returns "" if this match could be booked, or the reason it can't.
static func validate(match_data: Dictionary) -> String:
	var format_name: String = match_data["type"]
	if not FORMATS.has(format_name):
		return "Pick a match type."
	var format: Dictionary = FORMATS[format_name]
	var stip_name: String = match_data["stipulation"]
	if not get_allowed_stips(format_name).has(stip_name):
		return "%s can't be fought under %s rules." % [format_name, stip_name]
	# (Phase 68) A one-night tournament bout booked before its line-up is known has an empty side: Tournaments checks what can be judged now,
	# and the rest waits - the event page validates it again once the bouts before it have filled it in (see Tournaments.is_unresolved).
	if Tournaments.is_unresolved(match_data):
		return Tournaments.check_match(match_data)

	var sides: Array = match_data["sides"]
	if format.has("royal"):
		var count: int = get_participants(match_data).size()
		if count < int(format["royal"]["min"]) or count > int(format["royal"]["max"]):
			return "A %s needs %d to %d wrestlers (you have %d)." % [format_name, int(format["royal"]["min"]), int(format["royal"]["max"]), count]
		for side in sides:
			if side.size() != 1:
				return "In a %s everyone fights for themselves." % format_name
	else:
		var wanted: Array = format["sides"]
		if sides.size() != wanted.size():
			return "%s needs %d sides." % [format_name, wanted.size()]
		for i in range(sides.size()):
			if sides[i].size() != int(wanted[i]):
				return "Side %d needs %s." % [i + 1, UITheme.plural(int(wanted[i]), "wrestler")]

	var seen: Dictionary = {}
	for wrestler_name in get_participants(match_data):
		if seen.has(wrestler_name):
			return "%s is in the match twice." % wrestler_name
		seen[wrestler_name] = true
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w == null:
			return "%s isn't on your roster." % wrestler_name
		if w.is_injured:
			return "%s is injured and can't be booked." % wrestler_name
		if w.is_resting:
			return "%s is resting and can't be booked." % wrestler_name
		if Resistance.is_walked_out(w):
			return "%s has walked out and can't be booked for %s." % [wrestler_name, UITheme.plural(Resistance.get_walkout_days_left(w), "more day")]
		if Discipline.is_suspended(w):
			return "%s is suspended and can't be booked for %s." % [wrestler_name, UITheme.plural(Discipline.get_suspension_days_left(w), "more day")]
		if Alignment.is_repackaging(w):
			return "%s is being repackaged and can't be booked for %s." % [wrestler_name, UITheme.plural(Alignment.get_repackage_days_left(w), "more day")]
		# (Phase 99) A foreign signing still waiting for a work visa.
		if TalentMarket.is_awaiting_visa(w):
			return "%s is waiting for a work visa and can't be booked for %s." % [wrestler_name, UITheme.plural(TalentMarket.get_visa_days_left(w), "more day")]

	# A Lumberjack match's named lumberjacks: fit to work, on the roster, and not in the ring themselves (the show-level rules - brand, booked
	# elsewhere tonight - are check_lumberjacks_for_show's).
	var lumberjack_problem: String = _check_lumberjacks(match_data)
	if lumberjack_problem != "":
		return lumberjack_problem
	# A crowd match's booked entry numbers, elimination goals and Iron Man (phase 57).
	var plan_problem: String = _check_crowd_plan(match_data)
	if plan_problem != "":
		return plan_problem
	# A retirement match (phase 61): the retiring wrestler is in it and on their retirement tour.
	var farewell_problem: String = Lifecycle.check_retirement_match(match_data)
	if farewell_problem != "":
		return farewell_problem

	# Mask vs. Hair needs a mask to put on the line, and hair on the unmasked side.
	if stip_name == "Mask vs. Hair":
		var anyone_masked: bool = false
		for wrestler_name in get_participants(match_data):
			var candidate: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if candidate != null and candidate.masked:
				anyone_masked = true
		if not anyone_masked:
			return "Mask vs. Hair needs a masked wrestler: nobody in it is wearing a mask."
		for wrestler_name in get_participants(match_data):
			var candidate: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if candidate != null and not candidate.masked and not candidate.has_hair_to_lose():
				return "%s has no hair to wager in a Mask vs. Hair match." % wrestler_name

	# Hair vs. Hair: both of them need hair to lose.
	if stip_name == "Hair vs. Hair":
		for wrestler_name in get_participants(match_data):
			var candidate: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if candidate != null and not candidate.has_hair_to_lose():
				return "%s has no hair to wager in a Hair vs. Hair match." % wrestler_name

	# (Phase 84) A Bra & Panties match is for women only.
	if stip_name == BRA_AND_PANTIES:
		for wrestler_name in get_participants(match_data):
			var candidate: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if candidate != null and not candidate.is_female():
				return "A Bra & Panties match is for female workers only: %s can't be in it." % Personas.display(wrestler_name)
	# (Phase 84) Worker boundaries: a refusal stops the booking - unless the booker has chosen to override it ("override_boundaries"; they
	# will object on the night, see Resistance), which is never allowed for an ABSOLUTE_BOUNDARIES one.
	for breach in check_boundaries(match_data):
		if bool(breach["absolute"]) or not bool(match_data.get("override_boundaries", false)):
			return String(breach["text"])

	# People who can't stand each other won't work together.
	# (In a crowd match like a battle royal nobody has to work with anybody in particular.)
	if not format.has("royal"):
		var refusal: String = Relationships.get_refusal(get_participants(match_data))
		if refusal != "":
			return refusal

	var booked_fall: String = String(match_data.get("fall_by", ""))
	if booked_fall != "" and is_multi_way(match_data):
		var fall_ok: bool = false
		for i in range(sides.size()):
			if i != int(match_data["winner_side"]) and sides[i].has(booked_fall):
				fall_ok = true
		if not fall_ok:
			return "%s can't take the fall: they are not on a losing side." % booked_fall

	# Men against women, and a title's division (see Divisions).
	var gender_problem: String = Divisions.check_match(match_data)
	if gender_problem != "":
		return gender_problem

	var winner_side: int = int(match_data["winner_side"])
	if winner_side < 0 or winner_side >= sides.size():
		return "Pick a winner."

	# A Briefcase Ladder match is FOR a title shot, never a title - and the shot it wins has to be at a real singles title.
	if stip_name == BRIEFCASE_STIP:
		var target: String = get_briefcase_target(match_data)
		if target != BRIEFCASE_ANY:
			var target_title: Title = _find_title(target)
			if target_title == null or not target_title.is_active or target_title.is_team_title():
				return "Pick a singles title for the briefcase (or any singles championship)."
	if match_data["is_title_match"]:
		if bool(get_stip(stip_name).get("no_title", false)):
			return "A %s match can't be for a title - it's for a shot at one." % stip_name
		if not bool(format["titles"]):
			return "A %s can't be for a title." % format_name
		var title: Title = _find_title(match_data["title_name"])
		if title == null or not title.is_active:
			return "Pick a title."
		if not title_fits(title, sides):
			return "The %s can't be defended in this kind of match." % title.title_name

	# How it is worked and how it ends.
	var directive_name: String = get_match_directive(match_data)
	if not DIRECTIVES.has(directive_name):
		return "Pick how the match is worked."
	if not get_allowed_directives(format_name).has(directive_name):
		return "A %s can't be worked as a %s." % [format_name, directive_name]
	var directive: Dictionary = DIRECTIVES[directive_name]
	if match_data["is_title_match"] and bool(directive.get("no_title", false)):
		return "A %s can't be for a title." % directive_name.to_lower()
	if directive.has("min_minutes"):
		var length: int = Shows.get_match_minutes(match_data)
		if length < int(directive["min_minutes"]) or length > int(directive["max_minutes"]):
			return "A %s runs %d to %d minutes." % [directive_name.to_lower(), int(directive["min_minutes"]), int(directive["max_minutes"])]
	var finish_name: String = get_match_finish(match_data)
	if not FINISHES.has(finish_name):
		return "Pick how the match ends."
	if not get_allowed_finishes(format_name, stip_name).has(finish_name):
		return "A %s under %s rules can't end in a %s." % [format_name, stip_name, finish_name.to_lower()]
	# (A No Contest - phase 111 - can come at any point: only the time limit needs the minutes.)
	if finish_name == TIME_LIMIT_DRAW:
		var length: int = Shows.get_match_minutes(match_data)
		if length < DRAW_MIN_MINUTES:
			return "A time-limit draw needs at least %d minutes." % DRAW_MIN_MINUTES
	var interferer: String = String(match_data.get("interferer", ""))
	if interferer != "":
		if finish_name != INTERFERENCE:
			return "Only an interference finish can have someone get involved."
		var helper: Wrestler = GameState.get_wrestler_by_name(interferer)
		if helper == null:
			return "%s isn't on your roster." % interferer
		if get_participants(match_data).has(interferer):
			return "%s is in the match and can't also interfere." % interferer
		if helper.is_injured or helper.is_resting or Resistance.is_walked_out(helper) or Alignment.is_repackaging(helper):
			return "%s isn't available to get involved." % interferer
	# (Phase 78) The guest commentator, and who causes a distraction or a botched interference.
	var guest: String = String(match_data.get("guest_commentator", ""))
	if guest != "":
		var guest_problem: String = check_outsider(guest, match_data, "guest commentator")
		if guest_problem != "":
			return guest_problem
	if finish_needs_commentator(finish_name) and guest == "":
		return "A commentary distraction needs a guest commentator on the match."
	# (Phase 85) The special guest referee - and a bias needs two sides to lean between.
	var referee: String = get_guest_referee(match_data)
	if referee != "":
		var ref_problem: String = check_guest_referee(referee, match_data)
		if ref_problem != "":
			return ref_problem
		if referee == guest:
			return "%s can't be the guest commentator and the referee." % referee
	if match_data.has("ref_bias") and get_referee_bias(match_data) != REF_BIAS_NEUTRAL and (referee == "" or sides.size() != 2):
		return "Only a guest referee in a two-sided match can be biased."
	var distractor: String = String(match_data.get("distractor", ""))
	if distractor != "":
		if not finish_has_cause(finish_name):
			return "Only a distraction or a backfired interference has someone causing it."
		var distractor_problem: String = check_outsider(distractor, match_data, "one causing it")
		if distractor_problem != "":
			return distractor_problem
		var cause: Wrestler = GameState.get_wrestler_by_name(distractor)
		if finish_name == BACKFIRE and (cause.is_injured or Storylines.is_written_off(cause)):
			return "%s can't run in to interfere right now." % distractor
	# A tournament bout (phase 55) has to stay that bout: its two wrestlers, one on one, and no draw in a knockout.
	var tournament_problem: String = Tournaments.check_match(match_data)
	if tournament_problem != "":
		return tournament_problem
	return ""


## Can this title be defended in a match with these sides? Singles titles need
## every side to be one wrestler; a Tag Team title, sides of two; a Trios title,
## sides of three; a Stable title, sides of three or more.
static func title_fits(title: Title, sides: Array) -> bool:
	for side in sides:
		match title.title_type:
			"Tag Team":
				if side.size() != 2:
					return false
			"Trios":
				if side.size() != 3:
					return false
			"Stable":
				if side.size() < 3:
					return false
			_:
				if side.size() != 1:
					return false
	return true


## Which titles could be defended in a format (its team sizes are fixed).
static func get_titles_for_format(format_name: String) -> Array[Title]:
	var found: Array[Title] = []
	var format: Dictionary = get_format(format_name)
	if not bool(format["titles"]) or format.has("royal"):
		return found
	var sides: Array = []
	for size in format["sides"]:
		var side: Array = []
		for i in range(int(size)):
			side.append("")
		sides.append(side)
	for title in GameState.titles:
		if title.is_active and title_fits(title, sides):
			found.append(title)
	return found


## Days until a head shaved in a Hair vs. Hair match has grown back to "Short" (see GameState._update_hair).
const HAIR_REGROW_DAYS: int = 90


## Settles a run Hair vs. Hair match: the loser's head is shaved and their morale takes a hit (a bigger one for a showman or a menace,
## whose look is their act). Safe to call on any match, any number of times: it only acts once, on a Hair vs. Hair match that has been
## run. The event page calls it as each match is settled (event_detail_screen._settle_hair); GameState._update_hair's daily sweep catches
## anything run another way. Returns the real name of the wrestler who was shaved, or "".
static func apply_hair_stakes(match_data: Dictionary) -> String:
	if String(match_data.get("stipulation", "")) != "Hair vs. Hair" or bool(match_data.get("hair_settled", false)):
		return ""
	var result: String = String(match_data.get("result", ""))
	if result == "" or result.begins_with("Match cancelled"):
		return ""
	match_data["hair_settled"] = true
	if is_draw(match_data) or match_data["sides"].size() != 2:
		return ""
	var losing_side: Array = match_data["sides"][1 - int(match_data["winner_side"])]
	if losing_side.is_empty():
		return ""
	var loser: Wrestler = GameState.find_wrestler_anywhere(String(losing_side[0]))
	if loser == null or not loser.has_hair_to_lose():
		return ""
	loser.hair_style = "Bald / Shaved"
	loser.shaved_until_day = GameState.get_total_days_elapsed() + HAIR_REGROW_DAYS
	var gimmick_text: String = loser.gimmick.to_lower()
	var vain: bool = gimmick_text.contains("showman") or gimmick_text.contains("menace")
	loser.morale = clampi(loser.morale - (15 if vain else 8), 0, 100)
	Inbox.post("Talent", "%s has been shaved bald" % loser.get_display_name(),
		"%s lost the Hair vs. Hair match and had their head shaved in the ring. They are not taking it well, and it will be months before it grows back." % loser.get_display_name(),
		"wrestler:%s" % loser.wrestler_name)
	return loser.wrestler_name


# --- The title-shot briefcase (phase 48) ---------------------------------------------------
##
## A "Briefcase Ladder" match's winner holds a briefcase (Wrestler.briefcase_*) good for one title shot - at the title named in the match's
## optional "briefcase_target" key, or at any singles title ("Any", the default) - for BRIEFCASE_DAYS. The event page offers the holder a
## cash-in against a singles title match on the card (see event_detail_screen._build_cash_in_buttons).

const BRIEFCASE_STIP: String = "Briefcase Ladder"
const BRIEFCASE_ANY: String = "Any"
const BRIEFCASE_DAYS: int = 365


## The title a Briefcase Ladder match is for: a title_name, or BRIEFCASE_ANY.
static func get_briefcase_target(match_data: Dictionary) -> String:
	var target: String = String(match_data.get("briefcase_target", BRIEFCASE_ANY))
	return target if target != "" else BRIEFCASE_ANY


## Can this briefcase (a Wrestler.briefcase_title) be cashed in on this title? "Any" covers every singles title.
static func briefcase_covers(briefcase_title: String, title: Title) -> bool:
	if title == null or title.is_team_title():
		return false
	return briefcase_title == BRIEFCASE_ANY or briefcase_title == title.title_name


## Settles a run Briefcase Ladder match: the winner holds the briefcase for BRIEFCASE_DAYS and the Inbox announces it. Safe to call on any
## match, any number of times: it only acts once ("briefcase_settled"), on a Briefcase Ladder match that has been run and not cancelled.
static func apply_briefcase_stakes(match_data: Dictionary) -> void:
	if String(match_data.get("stipulation", "")) != BRIEFCASE_STIP or bool(match_data.get("briefcase_settled", false)):
		return
	var result: String = String(match_data.get("result", ""))
	if result == "" or result.begins_with("Match cancelled"):
		return
	match_data["briefcase_settled"] = true
	var winner_side: int = int(match_data["winner_side"])
	if is_draw(match_data) or winner_side < 0 or winner_side >= match_data["sides"].size() or match_data["sides"][winner_side].is_empty():
		return
	var w: Wrestler = GameState.find_wrestler_anywhere(String(match_data["sides"][winner_side][0]))
	if w == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	w.briefcase_title = get_briefcase_target(match_data)
	w.briefcase_won_day = today
	w.briefcase_deadline_day = today + BRIEFCASE_DAYS
	var target_text: String = "any singles championship" if w.briefcase_title == BRIEFCASE_ANY else "the %s" % w.briefcase_title
	Inbox.post("Talent", "%s wins the briefcase" % w.get_display_name(),
		"%s climbed the ladder and pulled down the briefcase: a guaranteed shot at %s, to be cashed in any time in the next year - on any show, even straight after a title match." % [w.get_display_name(), target_text],
		"wrestler:%s" % w.wrestler_name)


# --- Crowd-match plans: entry spots, elimination goals, the Iron Man (phase 57) ----------------------------
##
## A crowd or timed-entry match can be booked in more detail than its winner (all optional; without them the order is drawn and the
## eliminations fall as MatchEngine sees fit):
##  - "entry_spots" {name: number}: who comes out at which number (formats with an entry order - takes_entry_spots); everyone else is drawn
##    into the numbers left when the match runs.
##  - "target_eliminations" {name: count}: how many a wrestler is booked to throw out (elimination formats - takes_elimination_goals); the
##    engine protects them until they get there and favours them as the eliminator.
##  - "iron_man" name: who is booked to last the longest stretch - drawn into one of the first two numbers unless given one, and (if they
##    don't win) the last one out.

## Formats whose entrants come in one after another, so an entry number means something.
const ENTRY_SPOT_FORMATS: Array[String] = ["Royal Rumble", "Gauntlet", "War Games", "Elimination Chamber"]


static func takes_entry_spots(format_name: String) -> bool:
	return ENTRY_SPOT_FORMATS.has(format_name)


## Formats that eliminate people one by one (Battle Royal, Royal Rumble, Gauntlet, Elimination Chamber).
static func takes_elimination_goals(format_name: String) -> bool:
	return bool(get_format(format_name).get("elimination", false))


## Any format with an entry order or eliminations can name an Iron Man.
static func takes_iron_man(format_name: String) -> bool:
	return takes_entry_spots(format_name) or takes_elimination_goals(format_name)


## The booked entry numbers ({} for a format that has none, or none booked).
static func get_entry_spots(match_data: Dictionary) -> Dictionary:
	if not takes_entry_spots(String(match_data.get("type", ""))):
		return {}
	return match_data.get("entry_spots", {})


## The booked elimination goals ({} for a format that eliminates nobody, or none booked).
static func get_target_eliminations(match_data: Dictionary) -> Dictionary:
	if not takes_elimination_goals(String(match_data.get("type", ""))):
		return {}
	return match_data.get("target_eliminations", {})


## Who is booked to last the longest ("" for none, or a format that can't have one).
static func get_iron_man(match_data: Dictionary) -> String:
	if not takes_iron_man(String(match_data.get("type", ""))):
		return ""
	return String(match_data.get("iron_man", ""))


## How many wrestlers go out in this match: everyone off the winning side.
static func count_victims(match_data: Dictionary) -> int:
	var winner_side: int = int(match_data.get("winner_side", -1))
	var winners: int = match_data["sides"][winner_side].size() if winner_side >= 0 and winner_side < match_data["sides"].size() else 0
	return get_participants(match_data).size() - winners


## "" or what is wrong with a match's plan (see validate): each name in the match, entry numbers 1 to the field size and each used once,
## elimination goals at least 1 and together no more than the wrestlers who go out, and an Iron Man who is in it.
static func _check_crowd_plan(match_data: Dictionary) -> String:
	var format_name: String = String(match_data["type"])
	var in_match: Array[String] = get_participants(match_data)
	var spots: Dictionary = match_data.get("entry_spots", {})
	if not spots.is_empty():
		if not takes_entry_spots(format_name):
			return "A %s has no entry order to book." % format_name
		var used: Dictionary = {}
		for spot_name in spots:
			var number: int = int(spots[spot_name])
			if not in_match.has(String(spot_name)):
				return "%s has an entry number but isn't in the match." % spot_name
			if number < 1 or number > in_match.size():
				return "Entry numbers run from 1 to %d." % in_match.size()
			if used.has(number):
				return "%s and %s can't both come out at #%d." % [used[number], spot_name, number]
			used[number] = String(spot_name)
	var goals: Dictionary = match_data.get("target_eliminations", {})
	if not goals.is_empty():
		if not takes_elimination_goals(format_name):
			return "Nobody is eliminated in a %s." % format_name
		var total: int = 0
		for goal_name in goals:
			if not in_match.has(String(goal_name)):
				return "%s has an elimination goal but isn't in the match." % goal_name
			if int(goals[goal_name]) < 1:
				return "An elimination goal is at least 1 (take %s's off instead)." % goal_name
			total += int(goals[goal_name])
		var victims: int = count_victims(match_data)
		if total > victims:
			return "The elimination goals add up to %d, but only %d go out." % [total, victims]
	var iron: String = String(match_data.get("iron_man", ""))
	if iron != "":
		if not takes_iron_man(format_name):
			return "A %s has no Iron Man." % format_name
		if not in_match.has(iron):
			return "%s is booked as the Iron Man but isn't in the match." % iron
	return ""


# --- Lumberjacks (phase 54) ------------------------------------------------------------------------
##
## A Lumberjack match may name the roster wrestlers who surround the ring ("lumberjacks", optional - without it the lumberjacks are unnamed
## extras and the match works as it always did). Named ones brawl at ringside, add heat and pull the match's quality towards the middle
## (see MatchEngine._lumberjack_effect).

const LUMBERJACK_STIP: String = "Lumberjack"
const LUMBERJACKS_MAX: int = 10
## How many "Fill Ringside" in the Match Builder puts round the ring.
const LUMBERJACKS_SUGGESTED: int = 6


## The lumberjacks named for a Lumberjack match, in the order they were picked ([] for any other match, or one booked without them).
static func get_lumberjacks(match_data: Dictionary) -> Array[String]:
	var names: Array[String] = []
	if String(match_data.get("stipulation", "")) != LUMBERJACK_STIP:
		return names
	for lumberjack_name in match_data.get("lumberjacks", []):
		if String(lumberjack_name) != "" and not names.has(String(lumberjack_name)):
			names.append(String(lumberjack_name))
	return names


## Why this wrestler can't stand at ringside tonight ("" if they can): injured, resting, walked out, suspended or being repackaged.
static func get_ringside_problem(w: Wrestler) -> String:
	if w == null:
		return "not on the roster"
	if w.is_injured:
		return "injured"
	if w.is_resting:
		return "resting"
	if Resistance.is_walked_out(w):
		return "walked out"
	if Discipline.is_suspended(w):
		return "suspended"
	if Alignment.is_repackaging(w):
		return "being repackaged"
	if TalentMarket.is_awaiting_visa(w):
		return "waiting for a work visa"
	# (Phase 76) Written off TV by an Injury Angle.
	if Storylines.is_written_off(w):
		return "written off TV"
	return ""


## The lumberjacks who are actually there when the match runs: on the roster, still fit to work ringside and not in the match themselves
## (anyone hurt or suspended since the booking simply doesn't turn up - the match isn't called off for it).
static func get_active_lumberjacks(match_data: Dictionary) -> Array[Wrestler]:
	var crew: Array[Wrestler] = []
	var in_match: Array[String] = get_participants(match_data)
	for lumberjack_name in get_lumberjacks(match_data):
		var w: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
		if w != null and get_ringside_problem(w) == "" and not in_match.has(lumberjack_name):
			crew.append(w)
	return crew


## "" or what is wrong with a match's lumberjacks (see validate): only a Lumberjack match has them, at most LUMBERJACKS_MAX, each once, none of
## them in the match, and each a roster wrestler fit to work.
static func _check_lumberjacks(match_data: Dictionary) -> String:
	var names: Array = match_data.get("lumberjacks", [])
	if names.is_empty():
		return ""
	if String(match_data["stipulation"]) != LUMBERJACK_STIP:
		return "Only a Lumberjack match has lumberjacks at ringside."
	if names.size() > LUMBERJACKS_MAX:
		return "A Lumberjack match takes at most %d lumberjacks." % LUMBERJACKS_MAX
	var in_match: Array[String] = get_participants(match_data)
	var seen: Dictionary = {}
	for entry in names:
		var lumberjack_name: String = String(entry)
		if seen.has(lumberjack_name):
			return "%s is at ringside twice." % lumberjack_name
		seen[lumberjack_name] = true
		if in_match.has(lumberjack_name):
			return "%s is in the match and can't also be a lumberjack." % lumberjack_name
		var w: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
		if w == null:
			return "%s isn't on your roster." % lumberjack_name
		var problem: String = get_ringside_problem(w)
		if problem != "":
			return "%s can't be a lumberjack: %s." % [lumberjack_name, problem]
	return ""


# --- Tournament bouts (phase 55) ---------------------------------------------------------------------------
##
## A match that is a bout of a tournament carries "tournament_id" (Tournament.tournament_id) and "tournament_match_index" (its index in
## Tournament.bracket_matches). Without them it is an ordinary match. The rules are Tournaments' (simulation/tournaments.gd).

## The tournament this match is a bout of ("" for an ordinary match).
static func get_tournament_id(match_data: Dictionary) -> String:
	return String(match_data.get("tournament_id", ""))


## Which bout of its tournament this match is (-1 for an ordinary match).
static func get_tournament_match_index(match_data: Dictionary) -> int:
	if get_tournament_id(match_data) == "":
		return -1
	return int(match_data.get("tournament_match_index", -1))


static func is_tournament_match(match_data: Dictionary) -> bool:
	return get_tournament_id(match_data) != ""


static func set_tournament_keys(match_data: Dictionary, tournament_id: String, index: int) -> void:
	match_data["tournament_id"] = tournament_id
	match_data["tournament_match_index"] = index


# --- Emergency substitutions (phase 72) -------------------------------------------------------------------------

## The wrestlers in an unrun match who can't work it right now (gone, hurt, resting, walked out, suspended, repackaging).
static func get_unavailable_participants(match_data: Dictionary) -> Array[String]:
	var found: Array[String] = []
	if String(match_data.get("result", "")) != "":
		return found
	for wrestler_name in get_participants(match_data):
		if get_ringside_problem(GameState.get_wrestler_by_name(wrestler_name)) != "":
			found.append(wrestler_name)
	return found


## Swaps `new_name` into `old_name`'s exact place in an unrun match (phase 72) - the same side and slot, with the stipulation, directive,
## finish, title and everyone else untouched; whatever the match said about `old_name` (who takes the fall, a booked entry number or
## elimination goal, the Iron Man, a retirement) moves to `new_name` or, for a retirement, lapses. A tournament bout is swapped through
## Tournaments.substitute_participant (so the whole tournament follows). The result must still pass validate and, on a show, the brand rules
## (Brands.check_card). Returns "" or why not (and then nothing changes).
static func substitute_in_match(match_data: Dictionary, old_name: String, new_name: String, show: Show = null) -> String:
	if String(match_data.get("result", "")) != "":
		return "That match has already been run."
	if not get_participants(match_data).has(old_name):
		return "%s isn't in that match." % old_name
	var w: Wrestler = GameState.get_wrestler_by_name(new_name)
	if w == null:
		return "%s isn't on your roster." % new_name
	var problem: String = get_ringside_problem(w)
	if problem != "":
		return "%s is %s." % [w.get_display_name(), problem]
	if get_participants(match_data).has(new_name):
		return "%s is already in that match." % w.get_display_name()
	if is_tournament_match(match_data):
		return Tournaments.substitute_participant(Tournaments.find_by_id(get_tournament_id(match_data)), old_name, new_name)
	if String(match_data.get("cash_in", "")) == old_name:
		return "%s is cashing in their own briefcase: nobody can do it for them." % Personas.display(old_name)
	if bool(match_data.get("is_title_match", false)):
		var title: Title = _find_title(String(match_data["title_name"]))
		if title != null and title.holder_names.has(old_name):
			return "%s is the champion: vacate the %s first (on its page), then swap them out." % [Personas.display(old_name), title.title_name]
	var swapped: Dictionary = match_data.duplicate(true)
	for side in swapped["sides"]:
		var at: int = Array(side).find(old_name)
		if at >= 0:
			side[at] = new_name
	for key in ["fall_by", "iron_man"]:
		if String(swapped.get(key, "")) == old_name:
			swapped[key] = new_name
	for key in ["entry_spots", "target_eliminations"]:
		var plan: Dictionary = swapped.get(key, {})
		if plan.has(old_name):
			plan[new_name] = plan[old_name]
			plan.erase(old_name)
	if String(swapped.get("retirement_match", "")) == old_name:
		swapped.erase("retirement_match")
	if String(swapped.get("interferer", "")) == new_name:
		swapped["interferer"] = ""
	# (Phase 78) Someone stepping into the match can't also be at the desk or causing its finish.
	for key in ["distractor", "guest_commentator", "guest_referee"]:
		if String(swapped.get(key, "")) == new_name:
			swapped[key] = ""
	if String(swapped.get("guest_commentator", "")) == "" and finish_needs_commentator(get_match_finish(swapped)):
		swapped["finish"] = DEFAULT_FINISH
	var lumberjacks: Array = swapped.get("lumberjacks", [])
	lumberjacks.erase(new_name)
	problem = validate(swapped)
	# (check_swap, not check_card: the wrestler being replaced is leaving the card, so they don't count towards the guest limit.)
	if problem == "" and show != null:
		problem = Brands.check_swap(show, old_name, new_name)
	if problem != "":
		return problem
	# In place: the card, the running order and any post-match angle keep pointing at the same match.
	match_data.clear()
	match_data.merge(swapped)
	return ""


## Makes a booked bout an ordinary match again (its tournament was abandoned, or the bout decided by a walkover).
static func clear_tournament_keys(match_data: Dictionary) -> void:
	match_data.erase("tournament_id")
	match_data.erase("tournament_match_index")


## Who wrestles in a match on this show (every match but `ignore` - the one being edited).
static func get_show_wrestlers(show: Show, ignore: Dictionary = {}) -> Array[String]:
	var names: Array[String] = []
	if show == null:
		return names
	for other in show.matches:
		if is_same(other, ignore):
			continue
		names.append_array(get_participants(other))
	return names


## The show-level lumberjack rules (validate has no show): each must belong on the show's brand and not be booked to wrestle in another match
## on it. "" if fine (or there is no show). `ignore` is the match being edited, which doesn't count as "another match".
static func check_lumberjacks_for_show(match_data: Dictionary, show: Show, ignore: Dictionary = {}) -> String:
	if show == null:
		return ""
	var booked: Array[String] = get_show_wrestlers(show, ignore)
	for lumberjack_name in get_lumberjacks(match_data):
		var w: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
		if w != null and not Brands.belongs_on(w, show):
			return "%s works another brand and can't stand at ringside on %s." % [lumberjack_name, show.show_name]
		if booked.has(lumberjack_name):
			return "%s is already wrestling on this card and can't also be a lumberjack." % lumberjack_name
	return ""


## How many times this stipulation was used on completed shows recently.

static func get_recent_uses(stip_name: String) -> int:
	var today: int = GameState.get_total_days_elapsed()
	var uses: int = 0
	for show in GameState.events:
		if not show.is_completed or today - show.scheduled_total_days > NOVELTY_WINDOW_DAYS:
			continue
		for match_data in show.matches:
			if match_data["result"] != "" and not String(match_data["result"]).begins_with("Match cancelled") and match_data["stipulation"] == stip_name:
				uses += 1
	return uses


## Crowds get tired of the same gimmick: 1.0 when fresh, down to 0.3.
static func get_novelty(stip_name: String) -> float:
	if stip_name == "Standard":
		return 1.0
	return maxf(NOVELTY_FLOOR, 1.0 - NOVELTY_LOSS_PER_USE * get_recent_uses(stip_name))


## How much of a stipulation's crowd bonus survives given the story behind the
## match: spectacles (cage, Hell in a Cell...) are huge at the end of a storyline
## and half as good with no story at all.
static func get_story_factor(stip_name: String, sides: Array) -> float:
	var stip: Dictionary = get_stip(stip_name)
	var related: Array[Storyline] = Storylines.find_related_sides(sides)
	var payoff: bool = false
	for story in related:
		if Storylines.is_payoff_stage(story):
			payoff = true
	if bool(stip["story"]):
		if payoff:
			return STORY_PAYOFF_FACTOR
		return STORY_ANY_FACTOR if not related.is_empty() else STORY_NONE_FACTOR
	return PLAIN_STORY_FACTOR if not related.is_empty() else PLAIN_NO_STORY_FACTOR if stip_name != "Standard" else 1.0


static func _find_title(title_name: String) -> Title:
	for title in GameState.titles:
		if title.title_name == title_name:
			return title
	return null
