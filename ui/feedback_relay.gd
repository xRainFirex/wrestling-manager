extends RefCounted
class_name FeedbackRelay

## Where the in-game "Report a Bug" (BugReportPopup) and "Send a Message" (FeedbackPopup) forms send to: YOUR relay (a small Cloudflare
## Worker - see tools/feedback_relay/README.md), never Discord directly. The relay holds the real Discord webhook addresses as secrets and
## passes each report on, so nothing in the game files can be used to post to your Discord channels.
##
## RELAY_URL is the one line to fill in once the relay is deployed (e.g. "https://wm-feedback.yourname.workers.dev"). Left empty, the forms
## say sending isn't set up and copy what was typed to the clipboard instead.

const RELAY_URL: String = "https://wm-feedback.rainfire.workers.dev"
## Sent with every request so the relay can turn away anything that isn't the game (a speed bump, not a secret - it is in the game files).
const CLIENT_NAME: String = "wrestling-manager"


static func is_configured() -> bool:
	return RELAY_URL.begins_with("https://")


## Sends a Discord-style `payload` (the embed the form built) to the relay as {"kind": kind, "payload": payload}. `kind` is "bug" or
## "message" (the relay picks the Discord channel by it). Returns the HTTPRequest's error, or ERR_UNCONFIGURED with no relay set.
static func post(http: HTTPRequest, kind: String, payload: Dictionary) -> Error:
	if not is_configured():
		return ERR_UNCONFIGURED
	var version: String = String(ProjectSettings.get_setting("application/config/version", "0"))
	var headers: PackedStringArray = ["Content-Type: application/json", "X-WM-Client: %s/%s" % [CLIENT_NAME, version]]
	return http.request(RELAY_URL, headers, HTTPClient.METHOD_POST, JSON.stringify({"kind": kind, "payload": payload}))


## A failed send, in words for the form (the relay answers 429 when someone sends too much too fast, 400 for a malformed report, 500 when
## it isn't set up). The relay's own explanation ({"message": ...} in the reply) is shown when it gave one.
static func describe_failure(result: int, response_code: int, body: PackedByteArray = PackedByteArray()) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "Couldn't reach the server - check your internet connection."
	if response_code == 429:
		return "Too many sent in a short time - please try again in a few minutes."
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8()) if not body.is_empty() else null
	if parsed is Dictionary and String((parsed as Dictionary).get("message", "")) != "":
		return "The server turned it down (HTTP %d): %s" % [response_code, String(parsed["message"])]
	return "The server turned it down (HTTP %d)." % response_code
