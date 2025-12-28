// Serves the worker on this computer with an empty database in memory: node local.mjs [--port=8788] [--free] [--fill=30]
// --free: no limit per sender, every request counts as a new one. --fill: so many made-up players in every mode.
import { createServer } from "node:http";
import { randomBytes } from "node:crypto";
import { Lookalike } from "./d1.mjs";
import worker from "./worker.mjs";

const option = (name, otherwise) => process.argv.find((word) => word.startsWith(`--${name}=`))?.split("=")[1] ?? otherwise;
const port = Number(option("port", 8788));
const free = process.argv.includes("--free");
const env = { DB: new Lookalike() };
const ctx = { waitUntil: (promise) => promise.catch(console.error) };
const dice = (least, most) => least + Math.floor(Math.random() * (most - least + 1));

for (let i = 0; i < Number(option("fill", 0)); i++) {
	for (const mode of ["siege", "write", "train"]) {
		const stage = mode === "siege" ? dice(1, 14) : dice(1, 3);
		const won = stage >= (mode === "siege" ? 10 : 3);
		const game = { version: "0.15.0", mech: "車馬炮象"[dice(0, 3)], tier: mode === "siege" ? dice(0, 2) : 0, won, stage, kills: dice(20, 90) * stage, seconds: dice(50, 70) * stage };
		const body = JSON.stringify({ action: "submit", mode, key: randomBytes(16).toString("hex"), name: `试玩${i + 1}`, game });
		const answer = await worker.fetch(new Request("http://local/api/board", { method: "POST", body, headers: { "CF-Connecting-IP": `fill-${i}` } }), env, ctx);
		if (!answer.ok) {
			throw new Error(await answer.text());
		}
	}
}

createServer(async (incoming, outgoing) => {
	const parts = [];
	for await (const part of incoming) {
		parts.push(part);
	}
	const headers = new Headers(Object.entries(incoming.headers).filter(([, value]) => typeof value === "string"));
	headers.set("CF-Connecting-IP", free ? randomBytes(8).toString("hex") : "127.0.0.1");
	const body = ["GET", "HEAD"].includes(incoming.method) ? undefined : Buffer.concat(parts);
	const answer = await worker.fetch(new Request(`http://127.0.0.1:${port}${incoming.url}`, { method: incoming.method, headers, body }), env, ctx);
	outgoing.writeHead(answer.status, Object.fromEntries(answer.headers));
	outgoing.end(Buffer.from(await answer.arrayBuffer()));
}).listen(port, "127.0.0.1", () => console.log(`http://127.0.0.1:${port}/api/board?mode=siege`));
