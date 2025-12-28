// The world leaderboard of 汉字机甲: a Cloudflare Worker with a D1 database bound as DB (tables: schema.sql).
// One file without imports, so that it can be pasted into the dashboard's editor. Cloudflare takes every export for
// an entrance, so there is only the one.
// The game runs on the player's device: a result cannot be proven, only impossible values are refused.

const PATH = "/api/board";
const MODES = ["siege", "write", "train"];
const MECHS = ["車", "馬", "炮", "象"];
const ORIGINS = ["https://renxijituan.com", "https://play.renxijituan.com"];
const LOCAL = /^http:\/\/(127\.0\.0\.1|localhost)(:\d{1,5})?$/;
const ROWS = 50;
const BODY = 2048; // Bytes.
const FRESH = 15; // Seconds that a list may be old.
const SLOT = 600; // Seconds of the short limit.
// Requests per sender in one slot and in one day. Friends share one Wi-Fi.
const LIMITS = { submit: [20, 200], other: [60, 1000] };
// Bounds that no real game leaves. Better a silly score than an honest player refused.
const MOST = { stage: 200, kills: 999999, seconds: 99999 };
const ROUND = 3; // A round of the siege can be called early, but not before 4 seconds of fighting.
const WINS = { write: 120, train: 90 }; // The stages alone take 155 and 114 seconds.
const KILLS = [500, 60]; // At once, and per second.

const ERRORS = {
	bad_request: [400, "请求不对，刷新页面再试。"],
	not_found: [404, "没有这个地址。"],
	foreign: [403, "这个网页不能提交成绩。"],
	bad_name: [400, "名字要 1 到 12 个字，以汉字、字母或数字开头。"],
	bad_game: [400, "这个成绩对不上，没有收下。"],
	too_often: [429, "操作太频繁了，过一会儿再试。"],
	too_big: [413, "内容太长了。"],
	server: [500, "榜单暂时连不上，稍后再试。"],
};
const CODES = { not_found: "bad_request", foreign: "bad_request" }; // The contract knows no others.

export default {
	async fetch(request, env, ctx) {
		const origin = request.headers.get("Origin");
		const known = origin !== null && (ORIGINS.includes(origin) || LOCAL.test(origin));
		let answer;
		try {
			answer = await route(request, env, ctx, origin === null || known);
		} catch (error) {
			if (!(error instanceof Refusal)) {
				console.error(error?.message ?? error);
			}
			answer = refuse(error instanceof Refusal ? error.code : "server");
		}
		answer.headers.set("Vary", "Origin");
		answer.headers.set("X-Content-Type-Options", "nosniff");
		if (known) {
			answer.headers.set("Access-Control-Allow-Origin", origin);
			if (request.method === "OPTIONS") {
				answer.headers.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
				answer.headers.set("Access-Control-Allow-Headers", "Content-Type");
				answer.headers.set("Access-Control-Max-Age", "86400");
			}
		}
		return answer;
	},
};

class Refusal extends Error {
	constructor(code) {
		super(code);
		this.code = code;
	}
}

function json(value, status = 200, cache = "no-store") {
	return new Response(JSON.stringify(value), { status, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": cache } });
}

function refuse(code) {
	const [status, words] = ERRORS[code];
	return json({ ok: false, error: CODES[code] ?? code, words }, status);
}

async function route(request, env, ctx, welcome) {
	const url = new URL(request.url);
	if (request.method === "GET" && url.pathname === "/") {
		return new Response("汉字机甲 世界榜单\n", { headers: { "Content-Type": "text/plain; charset=utf-8" } });
	}
	if (url.pathname !== PATH) {
		throw new Refusal("not_found");
	}
	if (request.method === "OPTIONS") {
		return new Response(null, { status: 204 });
	}
	if (request.method === "GET") {
		return board(url, env.DB, ctx);
	}
	if (request.method !== "POST") {
		throw new Refusal("not_found");
	}
	if (!welcome) {
		throw new Refusal("foreign");
	}
	const body = await read(request);
	if (typeof body.key !== "string" || !/^[0-9a-f]{32}$/i.test(body.key)) {
		throw new Refusal("bad_request");
	}
	const who = await sha256(body.key.toLowerCase()); // The key itself is never stored.
	const sender = request.headers.get("CF-Connecting-IP") ?? "";
	switch (body.action) {
		case "submit":
			return submit(body, who, sender, url, env.DB, ctx);
		case "me":
			return me(body, who, sender, env.DB);
		case "remove":
			return remove(who, sender, url, env.DB, ctx);
	}
	throw new Refusal("bad_request");
}

// ---- What the players may do ----

async function board(url, db, ctx) {
	const mode = url.searchParams.get("mode");
	if (!MODES.includes(mode) || url.searchParams.has("key")) {
		throw new Refusal("bad_request");
	}
	const shelf = globalThis.caches?.default; // Not there outside Cloudflare.
	const label = shelf && place(url, mode);
	const kept = await shelf?.match(label);
	if (kept) {
		return fresh(kept);
	}
	// The best rows are the beginning of the whole order, so a rank among them is the place in the world.
	const [rows, total] = await db.batch([
		db.prepare(`SELECT RANK() OVER (ORDER BY score DESC) AS place, * FROM
			(SELECT name, mech, tier, won, stage, kills, seconds, score, at FROM results WHERE mode = ?1 ORDER BY score DESC, at LIMIT ${ROWS})
			ORDER BY score DESC, at`).bind(mode),
		db.prepare("SELECT n FROM totals WHERE mode = ?1").bind(mode),
	]);
	const answer = json({ ok: true, mode, total: total.results[0]?.n ?? 0, rows: rows.results.map(shown) }, 200, `public, s-maxage=${FRESH}`);
	if (shelf) {
		ctx.waitUntil(shelf.put(label, answer.clone()));
	}
	return fresh(answer);
}

// Browsers ask again every time, only the copy here may be a few seconds old: whoever submits sees it at once.
// Not "max-age=0": Cloudflare's Browser Cache TTL makes four hours of it.
function fresh(answer) {
	const copy = new Response(answer.body, answer);
	copy.headers.set("Cache-Control", "no-store");
	return copy;
}

async function submit(body, who, sender, url, db, ctx) {
	if (!MODES.includes(body.mode)) {
		throw new Refusal("bad_request");
	}
	const name = clean(body.name);
	const game = checked(body.mode, body.game);
	await admit(db, sender, "submit");
	const now = Math.floor(Date.now() / 1000);
	// One transaction. The condition of the second statement keeps the better one of two results that come at once.
	const [, written, renamed, mine] = await db.batch([
		db.prepare("UPDATE totals SET n = n + 1 WHERE mode = ?1 AND NOT EXISTS (SELECT 1 FROM results WHERE who = ?2 AND mode = ?1)").bind(body.mode, who),
		db.prepare(`INSERT INTO results (who, mode, name, mech, tier, won, stage, kills, seconds, version, score, at)
			VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)
			ON CONFLICT (who, mode) DO UPDATE SET mech = excluded.mech, tier = excluded.tier, won = excluded.won, stage = excluded.stage,
			kills = excluded.kills, seconds = excluded.seconds, version = excluded.version, score = excluded.score, at = excluded.at
			WHERE excluded.score > results.score RETURNING mode`)
			.bind(who, body.mode, name, game.mech, game.tier, Number(game.won), game.stage, game.kills, game.seconds, game.version, score(body.mode, game), now),
		db.prepare("UPDATE results SET name = ?1 WHERE who = ?2 AND name <> ?1 RETURNING mode").bind(name, who),
		own(db, body.mode, who),
	]);
	const changed = new Set([...written.results, ...renamed.results].map((row) => row.mode));
	forget(url, [...changed], ctx);
	const row = shown(mine.results[0]);
	return json({ ok: true, place: row.place, total: mine.results[0].total, better: written.results.length > 0, row });
}

async function me(body, who, sender, db) {
	if (!MODES.includes(body.mode)) {
		throw new Refusal("bad_request");
	}
	await admit(db, sender, "other");
	const [mine, total] = await db.batch([own(db, body.mode, who), db.prepare("SELECT n FROM totals WHERE mode = ?1").bind(body.mode)]);
	const row = mine.results.length ? shown(mine.results[0]) : null;
	return json({ ok: true, place: row?.place ?? null, total: total.results[0]?.n ?? 0, row });
}

async function remove(who, sender, url, db, ctx) {
	await admit(db, sender, "other");
	const [, gone] = await db.batch([
		db.prepare("UPDATE totals SET n = n - 1 WHERE mode IN (SELECT mode FROM results WHERE who = ?1)").bind(who),
		db.prepare("DELETE FROM results WHERE who = ?1 RETURNING mode").bind(who),
	]);
	forget(url, gone.results.map((row) => row.mode), ctx);
	return json({ ok: true });
}

// ---- Rows and places ----

// Everything that counts in one number, the higher the better. Equal numbers share a place.
// The largest is 2 200 999999 99999, well inside the whole numbers that JavaScript keeps exactly.
function score(mode, game) {
	const quick = MOST.seconds - game.seconds;
	if (mode === "siege") {
		return ((game.tier * 1000 + game.stage) * 1e6 + game.kills) * 1e5 + quick;
	}
	// In write everybody who fells 死 in time has the same 155 seconds, so kills decide between them.
	return game.won ? 1e12 + quick * 1e6 + game.kills : game.stage * 1e6 + game.kills;
}

function own(db, mode, who) {
	return db.prepare(`SELECT 1 + (SELECT COUNT(*) FROM results AS other WHERE other.mode = mine.mode AND other.score > mine.score) AS place,
		(SELECT n FROM totals WHERE totals.mode = mine.mode) AS total, name, mech, tier, won, stage, kills, seconds, at
		FROM results AS mine WHERE who = ?1 AND mode = ?2`).bind(who, mode);
}

function shown(row) {
	return { place: row.place, name: row.name, mech: row.mech, tier: row.tier, won: row.won === 1, stage: row.stage, kills: row.kills, seconds: row.seconds, when: row.at };
}

function place(url, mode) {
	return new Request(`${url.origin}${PATH}?mode=${mode}`);
}

function forget(url, modes, ctx) {
	const shelf = globalThis.caches?.default;
	if (shelf && modes.length) {
		ctx.waitUntil(Promise.all(modes.map((mode) => shelf.delete(place(url, mode)))));
	}
}

// ---- What comes in ----

async function read(request) {
	if (Number(request.headers.get("Content-Length")) > BODY) {
		throw new Refusal("too_big");
	}
	const parts = [];
	let size = 0;
	const reader = request.body?.getReader();
	while (reader) {
		const { done, value } = await reader.read();
		if (done) {
			break;
		}
		size += value.length;
		if (size > BODY) {
			await reader.cancel();
			throw new Refusal("too_big");
		}
		parts.push(value);
	}
	const bytes = new Uint8Array(size);
	let at = 0;
	for (const part of parts) {
		bytes.set(part, at);
		at += part.length;
	}
	let body;
	try {
		body = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
	} catch {
		throw new Refusal("bad_request");
	}
	if (body === null || typeof body !== "object" || Array.isArray(body)) {
		throw new Refusal("bad_request");
	}
	return body;
}

function clean(name) {
	if (typeof name !== "string") {
		throw new Refusal("bad_name");
	}
	// The selectors after an emoji go silently. Anything else that cannot be seen is refused.
	const words = name.normalize("NFKC").replace(/[\uFE0E\uFE0F]/g, "").trim().replace(/ {2,}/g, " ");
	const hidden = /[\p{C}\p{Zl}\p{Zp}\p{Default_Ignorable_Code_Point}\u2800]|\p{M}{3}/u;
	if (!/^[\p{L}\p{Nd}\p{Script=Han}]/u.test(words) || hidden.test(words) || [...words].length > 12) {
		throw new Refusal("bad_name");
	}
	return words;
}

function checked(mode, game) {
	const bad = () => new Refusal("bad_game");
	if (game === null || typeof game !== "object") {
		throw bad();
	}
	const { version, mech, won } = game;
	const [tier, stage, kills, seconds] = [game.tier, game.stage, game.kills, game.seconds].map((value) => (typeof value === "number" ? Math.floor(value) + 0 : NaN));
	const within = (value, least, most) => value >= least && value <= most; // False for NaN.
	if (typeof version !== "string" || !/^[0-9A-Za-z.+-]{1,20}$/.test(version) || !MECHS.includes(mech) || typeof won !== "boolean") {
		throw bad();
	}
	const siege = mode === "siege";
	if (!within(tier, 0, siege ? 2 : 0) || !within(stage, siege ? 0 : 1, siege ? MOST.stage : 3)) {
		throw bad();
	}
	if (won && stage < (siege ? 10 : 3)) {
		throw bad();
	}
	const least = siege ? stage * ROUND : won ? WINS[mode] : (stage - 1) * 30;
	if (!within(seconds, least, MOST.seconds) || !within(kills, 0, Math.min(MOST.kills, KILLS[0] + KILLS[1] * seconds))) {
		throw bad();
	}
	return { version, mech, won, tier, stage, kills, seconds };
}

// ---- The limit per sender ----

// Counts one request, or refuses it. An address is never stored: only its hash with the day and a random salt, and
// the salt is deleted the next day. Without it nobody can find the address again by trying them all.
async function admit(db, address, kind) {
	const now = Math.floor(Date.now() / 1000);
	const day = Math.floor(now / 86400);
	const ask = () => db.prepare("SELECT salt FROM salts WHERE day = ?1").bind(day).first();
	let known = await ask();
	if (!known) { // The first one of the day tidies up.
		await db.batch([
			db.prepare("INSERT OR IGNORE INTO salts (day, salt) VALUES (?1, ?2)").bind(day, hex(crypto.getRandomValues(new Uint8Array(16)))),
			db.prepare("DELETE FROM salts WHERE day < ?1").bind(day),
			db.prepare("DELETE FROM senders WHERE day < ?1").bind(day),
			db.prepare("UPDATE totals SET n = (SELECT COUNT(*) FROM results WHERE results.mode = totals.mode)"),
		]);
		known = await ask();
	}
	const id = await sha256([known.salt, day, kind, home(address)].join("|"));
	const [slot, whole] = LIMITS[kind];
	// Past the limit nothing is written and nothing comes back.
	const counted = await db.prepare(`INSERT INTO senders (id, day, slot, slot_n, day_n) VALUES (?1, ?2, ?3, 1, 1)
		ON CONFLICT (id) DO UPDATE SET slot_n = CASE WHEN slot = excluded.slot THEN slot_n + 1 ELSE 1 END, slot = excluded.slot, day_n = day_n + 1
		WHERE day_n < ?5 AND (slot <> excluded.slot OR slot_n < ?4) RETURNING day_n`).bind(id, day, Math.floor(now / SLOT), slot, whole).first();
	if (!counted) {
		throw new Refusal("too_often");
	}
}

// One household has a whole /64 of IPv6 addresses.
function home(address) {
	if (!address.includes(":")) {
		return address;
	}
	const [head, tail] = address.toLowerCase().split("::");
	const front = head ? head.split(":") : [];
	const back = tail ? tail.split(":") : [];
	const middle = tail === undefined ? [] : Array(Math.max(0, 8 - front.length - back.length)).fill("0");
	return [...front, ...middle, ...back].slice(0, 4).map((group) => group.replace(/^0+(?=.)/, "")).join(":");
}

async function sha256(words) {
	return hex(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(words))));
}

function hex(bytes) {
	return [...bytes].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}
