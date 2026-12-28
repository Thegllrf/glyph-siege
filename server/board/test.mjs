// node --test server/board/test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { mock, test } from "node:test";
import { Lookalike, SCHEMA } from "./d1.mjs";
import worker from "./worker.mjs";

// The worker has one export only. Its inner functions are taken from a copy of the text.
const text = readFileSync(new URL("./worker.mjs", import.meta.url), "utf8");
const { checked, clean, home, score } = await import(`data:text/javascript;base64,${Buffer.from(`${text}\nexport { checked, clean, home, score };`).toString("base64")}`);

const PAGE = "https://renxijituan.com";
const BOARD = "https://board.renxijituan.com/api/board";
const key = (number) => number.toString(16).padStart(32, "0");
const GAMES = {
	siege: { version: "0.15.0", mech: "車", tier: 0, won: false, stage: 5, kills: 400, seconds: 300 },
	write: { version: "0.15.0", mech: "馬", tier: 0, won: true, stage: 3, kills: 300, seconds: 160 },
	train: { version: "0.15.0", mech: "炮", tier: 0, won: true, stage: 3, kills: 300, seconds: 130 },
};

// A world of its own for every test. Every request comes from a new address unless the test names one.
function world() {
	const env = { DB: new Lookalike() };
	const waits = [];
	const ctx = { waitUntil: (promise) => waits.push(promise) };
	let guests = 0;
	const send = async (path, init = {}) => {
		const headers = { "CF-Connecting-IP": `10.0.${guests >> 8}.${guests++ & 255}`, ...init.headers };
		const answer = await worker.fetch(new Request(new URL(path, BOARD), { ...init, headers, ...(init.body instanceof ReadableStream && { duplex: "half" }) }), env, ctx);
		await Promise.all(waits.splice(0));
		return answer;
	};
	const post = async (body, headers) => {
		const answer = await send(BOARD, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body), headers });
		return { status: answer.status, headers: answer.headers, ...(await answer.json()) };
	};
	const submit = (who, mode, game = {}, name = `玩家${who}`, headers) => post({ action: "submit", mode, key: key(who), name, game: { ...GAMES[mode], ...game } }, headers);
	const list = async (mode) => (await send(`${BOARD}?mode=${mode}`)).json();
	const rows = (sql) => env.DB.base.prepare(sql).all().map((row) => ({ ...row }));
	return { env, send, post, submit, list, rows };
}

async function refused(answer, status, code) {
	const body = answer instanceof Response ? { status: answer.status, ...(await answer.json()) } : answer;
	assert.equal(body.status, status);
	assert.equal(body.ok, false);
	assert.equal(body.error, code);
	assert.match(body.words, /^[\p{Script=Han}0-9 、，。]+$/u);
}

test("an empty board, and the shape of every answer", async () => {
	const { send, post, submit, list } = world();
	assert.deepEqual(await list("siege"), { ok: true, mode: "siege", total: 0, rows: [] });
	const { status, headers, ...first } = await submit(1, "siege", { tier: 2, won: true, stage: 10, kills: 1234, seconds: 610 }, "熙");
	assert.equal(status, 200);
	assert.equal(headers.get("Cache-Control"), "no-store");
	const row = { place: 1, name: "熙", mech: "車", tier: 2, won: true, stage: 10, kills: 1234, seconds: 610, when: first.row.when };
	assert.ok(Math.abs(row.when - Date.now() / 1000) < 5);
	assert.deepEqual(first, { ok: true, place: 1, total: 1, better: true, row });
	assert.deepEqual(await list("siege"), { ok: true, mode: "siege", total: 1, rows: [row] });
	const mine = await post({ action: "me", mode: "siege", key: key(1) });
	assert.deepEqual([mine.place, mine.total, mine.row], [1, 1, row]);
	const nobody = await post({ action: "me", mode: "siege", key: key(2) });
	assert.deepEqual([nobody.ok, nobody.place, nobody.total, nobody.row], [true, null, 1, null]);
	const home = await send("/");
	assert.match(home.headers.get("Content-Type"), /^text\/plain/);
	assert.ok((await home.text()).length < 40);
});

async function order(mode, games) {
	const { submit, list, post } = world();
	// Sent in a mixed order, so that the order of arrival cannot help.
	const mixed = games.map((_, i) => i).sort((a, b) => ((a * 7 + 3) % 11) - ((b * 7 + 3) % 11));
	for (const i of mixed) {
		assert.equal((await submit(i + 1, mode, games[i])).better, true);
	}
	const { rows, total } = await list(mode);
	assert.equal(total, games.length);
	assert.deepEqual(rows.map((row) => row.name), games.map((_, i) => `玩家${i + 1}`));
	assert.deepEqual(rows.map((row) => row.place), games.map((_, i) => i + 1));
	for (const [i] of games.entries()) {
		assert.equal((await post({ action: "me", mode, key: key(i + 1) })).place, i + 1);
	}
}

test("siege: difficulty, rounds, kills, then the shorter time", () => order("siege", [
	{ tier: 2, stage: 1, kills: 5, seconds: 40 },
	{ tier: 1, won: true, stage: 12, kills: 900, seconds: 800 },
	{ tier: 1, stage: 3, kills: 100, seconds: 100 },
	{ tier: 0, won: true, stage: 22, kills: 8000, seconds: 1300 },
	{ tier: 0, won: true, stage: 10, kills: 1501, seconds: 900 },
	{ tier: 0, won: true, stage: 10, kills: 1500, seconds: 400 },
	{ tier: 0, won: true, stage: 10, kills: 1500, seconds: 401 },
	{ tier: 0, stage: 9, kills: 9000, seconds: 420 },
	{ tier: 0, stage: 0, kills: 0, seconds: 3 },
]));

for (const mode of ["write", "train"]) {
	test(`${mode}: winners by time and then kills, the others by stage and kills`, () => order(mode, [
		{ won: true, kills: 10, seconds: 155 },
		{ won: true, kills: 9, seconds: 155 },
		{ won: true, kills: 900, seconds: 156 },
		{ won: true, kills: 900, seconds: 5000 },
		{ won: false, stage: 3, kills: 200, seconds: 150 },
		{ won: false, stage: 3, kills: 199, seconds: 100 },
		{ won: false, stage: 2, kills: 900, seconds: 80 },
		{ won: false, stage: 1, kills: 0, seconds: 0 },
	]));
}

test("equal results share a place and the next one is skipped", async () => {
	const { submit, list, post } = world();
	await submit(1, "siege", { kills: 500 });
	await submit(2, "siege");
	await submit(3, "siege", { mech: "象" });
	await submit(4, "siege", { kills: 399 });
	assert.deepEqual((await list("siege")).rows.map((row) => row.place), [1, 2, 2, 4]);
	assert.equal((await post({ action: "me", mode: "siege", key: key(3) })).place, 2);
	assert.equal((await submit(5, "siege", { kills: 398 })).place, 5);
	await submit(1, "write");
	assert.equal((await submit(2, "write", { mech: "象" })).place, 1);
	assert.equal((await submit(3, "write", { kills: 299 })).place, 3);
	const more = await submit(3, "write", { kills: 301 }); // As quick as before, with more kills.
	assert.deepEqual([more.better, more.place], [true, 1]);
});

test("only a better result replaces the old one", async () => {
	const { submit, list, rows } = world();
	assert.equal((await submit(1, "siege", { kills: 400 })).better, true);
	const worse = await submit(1, "siege", { kills: 399, mech: "象" });
	assert.deepEqual([worse.better, worse.row.kills, worse.row.mech], [false, 400, "車"]);
	assert.equal((await submit(1, "siege", { kills: 400 })).better, false);
	const better = await submit(1, "siege", { tier: 1, stage: 1, kills: 3, seconds: 31, mech: "象" });
	assert.deepEqual([better.better, better.row.tier, better.row.kills, better.row.mech, better.total], [true, 1, 3, "象", 1]);
	assert.equal((await list("siege")).rows.length, 1);
	assert.deepEqual(rows("SELECT n FROM totals WHERE mode = 'siege'"), [{ n: 1 }]);
});

test("two submissions of one player at once keep the better one", async () => {
	const { submit, list } = world();
	const answers = await Promise.all([900, 100, 1200, 300, 1100].map((kills) => submit(1, "siege", { kills })));
	assert.ok(answers.every((answer) => answer.ok && answer.total === 1));
	const { rows, total } = await list("siege");
	assert.deepEqual([rows.length, rows[0].kills, total], [1, 1200, 1]);
});

test("a new name holds for all three boards, also with a worse result", async () => {
	const { submit, list } = world();
	await submit(1, "siege", {}, "旧名");
	await submit(1, "write", {}, "旧名");
	await submit(2, "write", {}, "旧名");
	const answer = await submit(1, "siege", { kills: 1 }, "新名");
	assert.deepEqual([answer.better, answer.row.name], [false, "新名"]);
	assert.deepEqual((await list("write")).rows.map((row) => row.name).sort(), ["新名", "旧名"].sort());
	await submit(1, "train", {}, "再改");
	assert.equal((await list("siege")).rows[0].name, "再改");
});

test("remove takes the player off all three boards and nobody else", async () => {
	const { submit, list, post, rows } = world();
	for (const mode of ["siege", "write", "train"]) {
		await submit(1, mode);
		await submit(2, mode);
	}
	const { status, headers, ...answer } = await post({ action: "remove", key: key(1) });
	assert.deepEqual([status, answer], [200, { ok: true }]);
	for (const mode of ["siege", "write", "train"]) {
		const { total, rows: left } = await list(mode);
		assert.deepEqual([total, left.map((row) => row.name)], [1, ["玩家2"]]);
	}
	assert.equal((await post({ action: "remove", key: key(1) })).ok, true);
	assert.deepEqual(rows("SELECT DISTINCT n FROM totals"), [{ n: 1 }]);
});

test("at most 50 rows, but the place and the total go on", async () => {
	const { submit, list } = world();
	for (let i = 1; i <= 60; i++) {
		await submit(i, "siege", { kills: 1000 - i });
	}
	const { rows, total } = await list("siege");
	assert.deepEqual([rows.length, total, rows[49].place], [50, 60, 50]);
	const last = await submit(61, "siege", { kills: 1 });
	assert.deepEqual([last.place, last.total], [61, 61]);
});

test("the key is never stored", async () => {
	const { submit, rows } = world();
	await submit(0xabcdef, "siege");
	const [row] = rows("SELECT who FROM results");
	assert.match(row.who, /^[0-9a-f]{64}$/);
	for (const { name } of rows("SELECT name FROM sqlite_schema WHERE type = 'table'")) {
		assert.ok(!JSON.stringify(rows(`SELECT * FROM ${name}`)).includes("abcdef"), name);
	}
	// The same key in capitals is the same player.
	const { post } = world();
	const body = { action: "submit", mode: "siege", name: "甲", game: GAMES.siege };
	await post({ ...body, key: "ABCDEF".padStart(32, "0") });
	assert.equal((await post({ ...body, key: "abcdef".padStart(32, "0") })).total, 1);
});

test("impossible results are refused, unusual ones are not", async () => {
	const { submit, rows } = world();
	const bad = {
		siege: [{ tier: 3 }, { tier: -1 }, { stage: -1 }, { stage: 201, seconds: 90000 }, { won: true, stage: 9 }, { stage: 10, seconds: 29 }, { seconds: -5 },
			{ kills: -1 }, { kills: 100000 }, { kills: 1e7, seconds: 99999 }, { seconds: 100000 }, { mech: "卒" }, { mech: "" }, { mech: null }, { won: 1 }, { won: "true" },
			{ version: 15 }, { version: "" }, { version: "<b>" }, { stage: "5" }, { stage: null }, { kills: [400] }, { seconds: {} }, { tier: undefined }],
		write: [{ tier: 1 }, { stage: 0 }, { stage: 4 }, { won: true, stage: 2 }, { seconds: 119 }, { won: false, stage: 3, seconds: 59 }],
		train: [{ tier: 1 }, { stage: 0 }, { stage: 4 }, { won: true, stage: 2 }, { seconds: 89 }, { won: false, stage: 2, seconds: 29 }],
	};
	for (const [mode, games] of Object.entries(bad)) {
		for (const game of games) {
			await refused(await submit(1, mode, game), 400, "bad_game");
		}
	}
	const { post } = world();
	for (const game of [null, undefined, 5, "x", []]) {
		await refused(await post({ action: "submit", mode: "siege", key: key(1), name: "甲", game }), 400, "bad_game");
	}
	assert.deepEqual(rows("SELECT * FROM results"), []);
	const good = [["siege", { stage: 0, kills: 0, seconds: 0 }], ["siege", { won: true, stage: 60, kills: 90000, seconds: 5000 }], ["siege", { won: true, stage: 10, seconds: 60 }],
		["siege", { seconds: 300.9, kills: 400.0 }], ["write", { seconds: 155 }], ["train", { seconds: 114 }], ["train", { won: false, stage: 1, kills: 0, seconds: 0 }]];
	for (const [mode, game] of good) {
		assert.equal((await submit(1, mode, game)).status, 200, JSON.stringify(game));
	}
	assert.equal(checked("siege", { ...GAMES.siege, seconds: 300.9 }).seconds, 300);
	assert.ok(Object.is(checked("siege", { ...GAMES.siege, tier: -0 }).tier, 0));
});

test("one file with one export and no imports", () => {
	assert.doesNotMatch(text, /^import\b|\bimport\(/m);
	assert.deepEqual(text.match(/^export .*/gm), ["export default {"]);
});

test("the largest score is still an exact number", () => {
	const top = { tier: 2, won: true, stage: 200, kills: 999999, seconds: 0 };
	assert.ok(Number.isSafeInteger(score("siege", top)));
	assert.equal(score("siege", top) - score("siege", { ...top, seconds: 1 }), 1);
	assert.ok(score("siege", { ...top, stage: 1, kills: 0, seconds: 99999 }) > score("siege", { ...top, tier: 1 }));
	assert.ok(Number.isSafeInteger(score("write", { won: true, stage: 3, kills: 999999, seconds: 0 })));
	assert.ok(score("write", { won: true, stage: 3, kills: 0, seconds: 155 }) > score("write", { won: true, stage: 3, kills: 999999, seconds: 156 }));
	assert.ok(score("write", { won: true, stage: 3, kills: 0, seconds: 99999 }) > score("write", { won: false, stage: 3, kills: 999999, seconds: 0 }));
});

test("names", async () => {
	const good = { " 熙 ": "熙", "熙雨奶奶": "熙雨奶奶", "abc": "abc", "7号": "7号", "Ａｂｃ": "Abc", "雨　 奶奶": "雨 奶奶", "熙❤️": "熙❤", "ABCDEFGHIJKL": "ABCDEFGHIJKL",
		"𠮷野家": "𠮷野家", "々々": "々々", "a_b-c.d!": "a_b-c.d!", "José": "José", "나비": "나비", "熙😀": "熙😀", "a<b>'\"": "a<b>'\"", "ไก่กุ้ง": "ไก่กุ้ง" };
	for (const [name, wanted] of Object.entries(good)) {
		assert.equal(clean(name), wanted);
	}
	const bad = ["", "   ", "A".repeat(13), "熙".repeat(13), "_a", "<b>", "😀熙", "-", "熙\u200b雨", "熙\u202e雨", "熙\n雨", "a\u0000", "a\u00ad", "\u3164", "熙\u3164", "熙\u2800", "a\u2066b",
		"a\ud800", "a\u{e0041}", "a\u0301\u0302\u0303\u0304", "㍿".repeat(4), "熙\u2028雨", "熙\ufeff雨", 5, null, undefined, ["熙"], { a: 1 }];
	const { post, rows } = world();
	for (const name of bad) {
		await refused(await post({ action: "submit", mode: "siege", key: key(1), name, game: GAMES.siege }), 400, "bad_name");
	}
	assert.deepEqual(rows("SELECT * FROM results"), []);
});

test("SQL in a name is only a name", async () => {
	const { submit, list, rows } = world();
	const names = ["a');DROP--", "a' OR '1'='1", "a\";--", "a%' --", "x?1?2", "a\\' OR 1"];
	for (const [i, name] of names.entries()) {
		assert.equal((await submit(i + 1, "siege", {}, name)).row.name, name);
	}
	assert.equal((await list("siege")).total, names.length);
	assert.deepEqual(rows("SELECT name FROM results ORDER BY at, name").map((row) => row.name).sort(), [...names].sort());
});

test("malformed requests", async () => {
	const { send, post, rows } = world();
	const fine = { action: "submit", mode: "siege", key: key(1), name: "甲", game: GAMES.siege };
	for (const body of ["", "{", "null", "[]", "5", "\"x\"", "{\"action\":", "\u0000"]) {
		await refused(await post(body), 400, "bad_request");
	}
	await refused(await send(BOARD, { method: "POST", body: new Uint8Array([0x7b, 0xff, 0xfe, 0x7d]) }), 400, "bad_request");
	await refused(await send(BOARD, { method: "POST" }), 400, "bad_request");
	for (const wrong of [{ action: "drop" }, { action: undefined }, { action: "constructor" }, { mode: "all" }, { mode: undefined }, { mode: "__proto__" },
		{ key: undefined }, { key: 5 }, { key: "12" }, { key: key(1) + "0" }, { key: "g".repeat(32) }, { key: `${key(1)}\n` }]) {
		await refused(await post({ ...fine, ...wrong }), 400, "bad_request");
	}
	await refused(await post({ action: "me", mode: "x", key: key(1) }), 400, "bad_request");
	await refused(await post({ action: "remove" }), 400, "bad_request");
	assert.deepEqual(rows("SELECT * FROM results"), []);
	for (const path of [BOARD, `${BOARD}?mode=`, `${BOARD}?mode=all`, `${BOARD}?mode=siege&key=${key(1)}`]) {
		await refused(await send(path), 400, "bad_request");
	}
	for (const [path, method] of [["/x", "GET"], ["/api/board/", "GET"], ["/api", "POST"], ["/", "POST"], [BOARD, "PUT"], [BOARD, "DELETE"], ["/favicon.ico", "GET"]]) {
		await refused(await send(path, { method }), 404, "bad_request");
	}
});

test("a body over 2 KB is refused, also without a length", async () => {
	const { send, post } = world();
	const long = JSON.stringify({ action: "me", mode: "siege", key: key(1), more: "x".repeat(2100) });
	await refused(await post(long), 413, "too_big");
	await refused(await post(long, { "Content-Length": "10" }), 413, "too_big");
	let pulled = 0;
	const endless = new ReadableStream({ pull(controller) {
		pulled++;
		controller.enqueue(new Uint8Array(1000).fill(32));
	} });
	await refused(await send(BOARD, { method: "POST", body: endless }), 413, "too_big");
	assert.ok(pulled < 10);
	const words = JSON.stringify({ action: "me", mode: "siege", key: key(1), more: "" });
	assert.equal((await post(words.replace('""', JSON.stringify("x".repeat(2048 - words.length))))).status, 200);
	assert.equal((await post(words.replace('""', JSON.stringify("x".repeat(2049 - words.length))))).status, 413);
});

test("CORS for the pages of the game and this computer only", async () => {
	const { send, submit } = world();
	for (const origin of [PAGE, "https://play.renxijituan.com", "http://127.0.0.1:8060", "http://localhost:1", "http://localhost"]) {
		const asked = await send(BOARD, { method: "OPTIONS", headers: { Origin: origin, "Access-Control-Request-Method": "POST" } });
		assert.equal(asked.status, 204);
		assert.equal(asked.headers.get("Access-Control-Allow-Origin"), origin);
		assert.match(asked.headers.get("Access-Control-Allow-Methods"), /POST/);
		assert.match(asked.headers.get("Access-Control-Allow-Headers"), /content-type/i);
		assert.equal((await send(`${BOARD}?mode=siege`, { headers: { Origin: origin } })).headers.get("Access-Control-Allow-Origin"), origin);
		assert.equal((await submit(1, "siege", {}, "甲", { Origin: origin })).headers.get("Access-Control-Allow-Origin"), origin);
		// The page has to be able to read the errors too.
		assert.equal((await submit(1, "siege", { tier: 9 }, "甲", { Origin: origin })).headers.get("Access-Control-Allow-Origin"), origin);
	}
	for (const origin of ["https://evil.example", "http://renxijituan.com", "https://renxijituan.com.evil.example", "https://localhost", "http://localhost.evil.example", "http://127.0.0.1:80.evil.example", "null"]) {
		for (const init of [{ method: "OPTIONS" }, {}]) {
			const answer = await send(`${BOARD}?mode=siege`, { ...init, headers: { Origin: origin } });
			assert.equal(answer.headers.get("Access-Control-Allow-Origin"), null, origin);
			assert.equal(answer.headers.get("Vary"), "Origin");
		}
		await refused(await submit(2, "siege", {}, "乙", { Origin: origin }), 403, "bad_request");
	}
	assert.equal((await submit(3, "siege")).status, 200); // The game outside a browser sends no origin.
});

test("20 submissions in ten minutes, 200 a day, and nothing that tells the address", async (t) => {
	const start = Date.UTC(2027, 0, 5, 0, 0, 0);
	mock.timers.enable({ apis: ["Date"], now: start });
	t.after(() => mock.timers.reset());
	const { submit, post, rows } = world();
	const from = { "CF-Connecting-IP": "203.0.113.7" };
	const go = () => submit(1, "siege", {}, "甲", from);
	let taken = 0;
	for (let slot = 0; slot < 10; slot++) {
		for (let i = 0; i < 20; i++) {
			assert.equal((await go()).status, 200);
			taken++;
		}
		await refused(await go(), 429, "too_often");
		mock.timers.tick(600_000);
	}
	assert.equal(taken, 200);
	await refused(await go(), 429, "too_often"); // The day is used up.
	assert.equal((await submit(2, "siege", {}, "乙", { "CF-Connecting-IP": "203.0.113.8" })).status, 200);
	// Looking and leaving still work.
	assert.equal((await post({ action: "me", mode: "siege", key: key(1) }, from)).status, 200);
	assert.equal((await post({ action: "remove", key: key(1) }, from)).status, 200);
	const before = rows("SELECT * FROM senders");
	assert.equal(before.length, 3);
	assert.equal(Math.max(...before.map((row) => row.day_n)), 200);
	assert.ok(!JSON.stringify([before, rows("SELECT * FROM salts"), rows("SELECT * FROM results")]).includes("203.0"));
	mock.timers.setTime(start + 86_400_000);
	assert.equal((await go()).status, 200);
	const after = rows("SELECT * FROM senders");
	assert.equal(after.length, 1);
	assert.ok(before.every((row) => row.id !== after[0].id));
	assert.equal(rows("SELECT * FROM salts").length, 1);
});

test("the limit holds when all come at once, and refused requests are not counted", async () => {
	const { submit, rows } = world();
	const answers = await Promise.all(Array.from({ length: 30 }, (_, i) => submit(i, "siege", {}, "甲", { "CF-Connecting-IP": "198.51.100.1" })));
	assert.equal(answers.filter((answer) => answer.status === 200).length, 20);
	assert.equal(rows("SELECT COUNT(*) AS n FROM results")[0].n, 20);
	const other = world();
	for (let i = 0; i < 30; i++) {
		await other.submit(1, "siege", { tier: 9 }, "甲", { "CF-Connecting-IP": "198.51.100.1" });
	}
	assert.equal((await other.submit(1, "siege", {}, "甲", { "CF-Connecting-IP": "198.51.100.1" })).status, 200);
});

test("one household has one counter in IPv6", () => {
	assert.equal(home("203.0.113.7"), "203.0.113.7");
	assert.equal(home("2001:db8:1:2:aaaa:bbbb:cccc:dddd"), "2001:db8:1:2");
	assert.equal(home("2001:0DB8:1:2::9"), "2001:db8:1:2");
	assert.equal(home("2001:db8::1"), "2001:db8:0:0");
	assert.equal(home("::1"), "0:0:0:0");
	assert.notEqual(home("2001:db8:1:3::9"), home("2001:db8:1:2::9"));
});

test("a row that was deleted by hand is out of the total the next day", async (t) => {
	mock.timers.enable({ apis: ["Date"], now: Date.UTC(2027, 0, 5) });
	t.after(() => mock.timers.reset());
	const { env, submit, list } = world();
	await submit(1, "siege");
	await submit(2, "siege");
	env.DB.base.exec("DELETE FROM results WHERE name = '玩家1'");
	assert.equal((await list("siege")).total, 2);
	mock.timers.tick(86_400_000);
	assert.equal((await submit(2, "siege")).total, 1);
});

test("the shelf of Cloudflare: a list is kept for a moment, a new result clears it", async (t) => {
	const kept = new Map();
	globalThis.caches = { default: {
		match: async (request) => kept.get(request.url)?.clone(),
		put: async (request, answer) => void kept.set(request.url, answer),
		delete: async (request) => kept.delete(request.url),
	} };
	t.after(() => delete globalThis.caches);
	const { env, send, submit, list, post } = world();
	await submit(1, "siege");
	const first = await send(`${BOARD}?mode=siege&x=1`, { headers: { Origin: PAGE } });
	assert.equal(first.headers.get("Cache-Control"), "no-store"); // Cloudflare makes four hours of a "max-age=0".
	assert.deepEqual([...kept.keys()], [`${BOARD}?mode=siege`]);
	assert.equal(kept.get(`${BOARD}?mode=siege`).headers.get("Access-Control-Allow-Origin"), null);
	env.DB.base.exec("UPDATE results SET name = '背后'");
	const second = await send(`${BOARD}?mode=siege`, { headers: { Origin: "http://localhost:5" } });
	assert.equal(second.headers.get("Access-Control-Allow-Origin"), "http://localhost:5");
	assert.equal((await second.json()).rows[0].name, "玩家1"); // From the shelf.
	await submit(2, "write");
	assert.equal(kept.size, 1);
	await submit(2, "siege");
	assert.equal((await list("siege")).total, 2);
	await post({ action: "remove", key: key(2) });
	assert.equal((await list("siege")).total, 1);
});

test("a broken database is our fault and tells nothing", async (t) => {
	t.mock.method(console, "error", () => {});
	const ctx = { waitUntil() {} };
	for (const env of [{}, { DB: { prepare: () => { throw new Error("secret"); } } }]) {
		const answer = await worker.fetch(new Request(`${BOARD}?mode=siege`, { headers: { Origin: PAGE } }), env, ctx);
		assert.equal(answer.headers.get("Access-Control-Allow-Origin"), PAGE);
		const words = await answer.clone().text();
		assert.ok(!words.includes("secret"));
		await refused(answer, 500, "server");
	}
});

test("the tables: every statement alone, twice, and the order comes from the index", async () => {
	const { env, submit, rows } = world();
	await submit(1, "siege");
	const statements = SCHEMA.replace(/^--.*$/gm, "").split(";").map((one) => one.trim()).filter(Boolean);
	assert.equal(statements.length, 8);
	for (const one of [...statements, ...statements]) {
		env.DB.base.prepare(one).run();
	}
	assert.deepEqual(rows("SELECT n FROM totals WHERE mode = 'siege'"), [{ n: 1 }]);
	assert.ok(SCHEMA.split("\n").filter(Boolean).every((line) => line.startsWith("--") || line.endsWith(";")), "one line each");
	const plan = (sql) => rows(`EXPLAIN QUERY PLAN ${sql}`).map((row) => row.detail).join("\n");
	const top = plan("SELECT name, score, at FROM results WHERE mode = 'siege' ORDER BY score DESC, at LIMIT 50");
	assert.match(top, /results_order/);
	assert.doesNotMatch(top, /TEMP B-TREE/);
	assert.match(plan("SELECT COUNT(*) FROM results WHERE mode = 'siege' AND score > 5"), /COVERING INDEX results_order \(mode=\? AND score>\?\)/);
	assert.match(plan("UPDATE results SET name = 'x' WHERE who = 'y' AND name <> 'x'"), /SEARCH results USING INDEX sqlite_autoindex/);
});
