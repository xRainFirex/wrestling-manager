// Wrestling Manager feedback relay - a Cloudflare Worker.
//
// The game's "Report a Bug" and "Send a Message" forms POST here ({"kind": "bug" | "message", "payload": <a Discord webhook body>}).
// This worker checks the request, cleans the payload down to what Discord needs, and forwards it to the right Discord webhook. The
// webhook addresses are Worker SECRETS (BUG_WEBHOOK_URL, MESSAGE_WEBHOOK_URL) - they are never in the game files, so nobody with a copy
// of the game can post to your channels directly, and you can rotate them any time without shipping a new build.
//
// Protection (a determined spammer can still send junk through the game's own form - this keeps it slow and harmless):
//  - only POST, only JSON, only from the game's client header, and at most MAX_BODY_BYTES;
//  - only the fields Discord needs are passed on, trimmed to Discord's limits, and mentions (@everyone, @here, roles) are always off;
//  - each IP address may send at most RATE_LIMIT requests per RATE_WINDOW_SECONDS (kept per Cloudflare location, in memory).

const MAX_BODY_BYTES = 16 * 1024;
const RATE_LIMIT = 5;
const RATE_WINDOW_SECONDS = 600;
const CLIENT_PREFIX = "wrestling-manager/";

// Discord's limits.
const LIMITS = { content: 2000, username: 80, title: 256, description: 4096, fieldName: 256, fieldValue: 1024, fields: 25, author: 256, footer: 2048, total: 6000 };

const recent = new Map(); // ip -> [timestamps in ms]

function reply(status, message) {
  return new Response(JSON.stringify({ ok: status < 300, message }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function rateLimited(ip) {
  const now = Date.now();
  const windowStart = now - RATE_WINDOW_SECONDS * 1000;
  const times = (recent.get(ip) || []).filter((t) => t > windowStart);
  if (times.length >= RATE_LIMIT) {
    recent.set(ip, times);
    return true;
  }
  times.push(now);
  recent.set(ip, times);
  // Keep the map from growing forever.
  if (recent.size > 5000) {
    for (const [key, value] of recent) {
      if (value.every((t) => t <= windowStart)) recent.delete(key);
    }
  }
  return false;
}

function text(value, max) {
  return typeof value === "string" ? value.slice(0, max) : undefined;
}

// Rebuilds one embed from only the fields we allow.
function cleanEmbed(embed) {
  if (typeof embed !== "object" || embed === null) return null;
  const out = {};
  const title = text(embed.title, LIMITS.title);
  if (title) out.title = title;
  const description = text(embed.description, LIMITS.description);
  if (description) out.description = description;
  if (Number.isInteger(embed.color) && embed.color >= 0 && embed.color <= 0xffffff) out.color = embed.color;
  if (typeof embed.timestamp === "string" && embed.timestamp.length <= 40) out.timestamp = embed.timestamp;
  if (embed.author && typeof embed.author.name === "string") out.author = { name: embed.author.name.slice(0, LIMITS.author) };
  if (embed.footer && typeof embed.footer.text === "string") out.footer = { text: embed.footer.text.slice(0, LIMITS.footer) };
  if (Array.isArray(embed.fields)) {
    out.fields = embed.fields.slice(0, LIMITS.fields)
      .filter((f) => f && typeof f.name === "string" && typeof f.value === "string")
      .map((f) => ({ name: f.name.slice(0, LIMITS.fieldName), value: f.value.slice(0, LIMITS.fieldValue) || "-", inline: f.inline === true }));
  }
  return out;
}

function embedLength(embed) {
  let length = (embed.title || "").length + (embed.description || "").length + (embed.author ? embed.author.name.length : 0) + (embed.footer ? embed.footer.text.length : 0);
  for (const f of embed.fields || []) length += f.name.length + f.value.length;
  return length;
}

export default {
  async fetch(request, env) {
    if (request.method !== "POST") return reply(405, "POST only.");
    const client = request.headers.get("X-WM-Client") || "";
    if (!client.startsWith(CLIENT_PREFIX)) return reply(403, "Unknown client.");
    if (!(request.headers.get("Content-Type") || "").includes("application/json")) return reply(415, "JSON only.");

    const ip = request.headers.get("CF-Connecting-IP") || "unknown";
    if (rateLimited(ip)) return reply(429, "Too many requests - try again later.");

    const raw = await request.text();
    if (raw.length > MAX_BODY_BYTES) return reply(413, "Too large.");
    let body;
    try {
      body = JSON.parse(raw);
    } catch {
      return reply(400, "Not valid JSON.");
    }

    const secretName = body.kind === "bug" ? "BUG_WEBHOOK_URL" : body.kind === "message" ? "MESSAGE_WEBHOOK_URL" : null;
    if (!secretName) return reply(400, "Unknown kind.");
    // A missing (or misnamed) secret is the relay's set-up, not the report - say exactly which one.
    const webhook = env[secretName];
    if (typeof webhook !== "string" || !webhook.startsWith("https://discord.com/api/webhooks/")) {
      return reply(500, `The relay isn't set up yet: its ${secretName} secret is missing.`);
    }
    const payload = body.payload || {};
    if (!Array.isArray(payload.embeds) || payload.embeds.length < 1) return reply(400, "Missing embed.");

    const embed = cleanEmbed(payload.embeds[0]);
    if (!embed || (!embed.title && !embed.description)) return reply(400, "Empty report.");
    if (embedLength(embed) > LIMITS.total) return reply(400, "Report too long.");

    const clean = {
      username: text(payload.username, LIMITS.username) || "Wrestling Manager",
      embeds: [embed],
      allowed_mentions: { parse: [] }, // never ping anyone, whatever was typed
    };
    const content = text(payload.content, LIMITS.content);
    if (content) clean.content = content;

    const discord = await fetch(webhook, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(clean),
    });
    if (discord.ok) return new Response(null, { status: 204 });
    // Don't pass Discord's own error details back to the game.
    return reply(502, "Couldn't deliver the report.");
  },
};
