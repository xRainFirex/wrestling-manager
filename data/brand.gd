extends Resource
class_name Brand

## One brand of a split promotion ("Red", "Blue"): its own roster, shows and titles. The list of them is
## GameState.brands (empty = the roster is not split). Which wrestler belongs to which brand is
## Wrestler.brand; shows and titles carry a brand name too ("Unassigned" = open to everyone). Rules live in
## simulation/brands.gd; the Brands screen displays them.

@export var brand_name: String = ""
@export var color: Color = Color("#d4a017")
## Phase 65 - the brand's on-screen GENERAL MANAGER, by name: a wrestler on your roster, a member of staff (an on-screen Manager, or
## anyone backstage), an alumnus, or Brands.ANONYMOUS_GM ("" = none). See Brands' GM section.
@export var general_manager: String = ""
## Phase 65 - an Anonymous GM's current directive (Brands.weekly_update): {"kind" ("feature" / "pairing" / "bench"), "names": [..],
## "text", "day"}; {} = none. Judged against the brand's shows a week later.
@export var gm_directive: Dictionary = {}
## (Phase 111) The brand's match menu: stipulations its shows don't book (MatchTypes.check_stipulation_allowed_for_show refuses them, and
## the Match Builder greys them out). Set on the Brands screen. A defaulted export.
@export var banned_stipulations: Array[String] = []
## Phase 65 - the brand's own Locker Room Leader (a wrestler on this brand, by name; "" = none - the promotion-wide leader covers it).
## See LockerRoom's brand leaders.
@export var locker_room_leader: String = ""
