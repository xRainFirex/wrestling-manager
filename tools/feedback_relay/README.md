# Feedback relay - setup guide

The game's **Report a Bug** and **Send a Message** forms used to post straight to two Discord webhooks, whose secret
addresses were written into the game files. Anyone with a copy of the game could dig them out and post (or spam) your
channels. Now the game sends to **your relay** instead - a tiny free Cloudflare Worker (`worker.js`) that keeps the
Discord addresses private, checks each report and passes it on.

You need to do three things once: **replace the old webhooks**, **put the relay online**, and **tell the game its address**.
Allow about 15 minutes. Everything here is free.

---

## 1. Replace the two Discord webhooks (do this first)

The old addresses are in every build you've shared, so they should stop working.

1. In Discord, open your server -> **Server Settings** -> **Integrations** -> **Webhooks**.
2. Click the bug-report webhook -> **Delete Webhook**. Do the same for the messages webhook.
3. Click **New Webhook**, name it `Wrestling Manager Bug Reports`, pick your bug-report channel, and click
   **Copy Webhook URL**. Paste it somewhere private for a minute (Notepad - don't save it in the game folder).
4. Make a second one, `Wrestling Manager Messages`, for your messages channel, and copy its URL too.

Treat these URLs like passwords: they only ever go into Cloudflare (step 2), never into the game.

## 2. Put the relay online (Cloudflare Workers)

1. Create a free account at **https://dash.cloudflare.com/sign-up** (no card needed for Workers).
2. Open a terminal **in this folder** (`tools/feedback_relay`). In the Claude app you can ask for it, or in Windows:
   open the folder in File Explorer, click the address bar, type `powershell` and press Enter.
3. Log Wrangler (Cloudflare's tool - `npx` fetches it for you) in to your account. A browser window opens; click **Allow**:

   ```
   npx wrangler login
   ```

4. Put the relay online:

   ```
   npx wrangler deploy
   ```

   At the end it prints the relay's address, like `https://wm-feedback.YOURNAME.workers.dev`. Copy it.

5. Give the relay the two new webhook addresses from step 1. **Type each command exactly as shown** - the name after `put`
   (`BUG_WEBHOOK_URL`) is the secret's *name*; don't put the webhook address there. Wrangler then asks
   `Enter a secret value:` - **that** is where you paste the address (it isn't shown on screen), then press Enter:

   ```
   npx wrangler secret put BUG_WEBHOOK_URL
   ```

   ```
   npx wrangler secret put MESSAGE_WEBHOOK_URL
   ```

## 3. Tell the game where the relay is

1. Open `ui/feedback_relay.gd` and set the one line:

   ```gdscript
   const RELAY_URL: String = "https://wm-feedback.YOURNAME.workers.dev"
   ```

2. Run the game, open **Report a Bug** from the menu, send a test report, and check it arrives in Discord.
3. Export a new build and share that one (older builds still point at the deleted webhooks, so their forms just fail
   and copy the report to the clipboard).

---

## Good to know

- **Rotating again later** (say a channel gets spammed): make a new webhook in Discord, run the matching
  `npx wrangler secret put ...` command with the new address, then delete the old webhook. No new game build needed.
- **What the relay allows**: POSTs from the game only (it checks the game's client header), JSON under 16 KB, the fields
  Discord needs trimmed to Discord's limits, and **no @everyone / @here / role pings**, ever. Each sender (IP address) can
  send **5 reports per 10 minutes**. Change `RATE_LIMIT` / `RATE_WINDOW_SECONDS` in `worker.js` and run `npx wrangler deploy`
  again to adjust.
- **Honest limits**: the relay's address is in the game, so someone determined could still send junk *through* it - but only
  in the game's report format, only a few at a time, and never pinging anyone. If that ever happens, see Cloudflare's
  dashboard -> Workers -> wm-feedback for the traffic, and you can pause the Worker there.
- **Cost**: Cloudflare's free plan allows 100,000 requests a day - far more than a game's bug reports will use.
- **Seeing what happened**: `npx wrangler tail` (in this folder) shows requests live while you test.
- **Checking the secrets**: `npx wrangler secret list` should show exactly two names, `BUG_WEBHOOK_URL` and `MESSAGE_WEBHOOK_URL`.
  If a name there is a long `https://discord.com/...` address, the address went in as the name by mistake: delete it with
  `npx wrangler secret delete "<that name>"`, make a fresh webhook in Discord (that address has been on show), and add it again
  as in step 2.5. If the game says "The relay isn't set up yet: its ... secret is missing", this is what to check.
