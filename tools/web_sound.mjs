// Listens to what an export for the browser sends to the loudspeaker. Silence fails, and so does a loop that starts again and again.
// node tools/web_sound.mjs <folder made by tools/web.py>
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

const LEAST = 0.01; // Of 1, the mean level of the music. It lies near 0.05.
const STARTS = 6; // Three loops for each piece of music, and one change at most while we listen.

// In the page: a second way out of everything that goes to the loudspeaker. A cut there cuts here as well.
function listen() {
	const node = AudioNode.prototype;
	const connect = node.connect;
	const meters = new Map();
	node.connect = function (to, ...rest) {
		if (to instanceof AudioDestinationNode) {
			if (!meters.has(this.context)) meters.set(this.context, new AnalyserNode(this.context, { fftSize: 32768 }));
			connect.call(this, meters.get(this.context));
		}
		return connect.call(this, to, ...rest);
	};
	const start = AudioBufferSourceNode.prototype.start;
	let starts = 0;
	AudioBufferSourceNode.prototype.start = function (...when) {
		if (this.buffer?.duration > 10) starts++;
		return start.apply(this, when);
	};
	// Seconds -> the mean level and the highest sample, and how many long sounds began.
	window.hear = async (seconds) => {
		starts = 0;
		let sum = 0, count = 0, top = 0;
		for (const end = performance.now() + seconds * 1000; performance.now() < end;) {
			await new Promise((done) => setTimeout(done, 700));
			for (const meter of meters.values()) {
				const wave = new Float32Array(meter.fftSize);
				meter.getFloatTimeDomainData(wave);
				for (const value of wave) {
					sum += value * value;
					top = Math.max(top, Math.abs(value));
				}
			}
			count += 32768;
		}
		return { level: Math.sqrt(sum / count), top, starts };
	};
}

const folder = process.argv[2];
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((ask, answer) => {
	const name = decodeURIComponent(new URL(ask.url, 'http://x').pathname);
	const file = path.join(folder, path.normalize(name === '/' ? '/index.html' : name));
	if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) return void answer.writeHead(404).end();
	answer.writeHead(200, { 'Content-Type': types[path.extname(file)] ?? 'application/octet-stream', 'Content-Length': fs.statSync(file).size });
	fs.createReadStream(file).pipe(answer);
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'web-sound-'));
const chrome = spawn(process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--remote-debugging-port=0',
	`--user-data-dir=${profile}`, '--no-first-run', '--no-default-browser-check', '--mute-audio', '--autoplay-policy=user-gesture-required', '--window-size=1600,900',
	...(process.platform === 'darwin' ? ['--use-angle=metal'] : []), 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
process.on('exit', () => chrome.kill());
const port = await new Promise((done, fail) => {
	let text = '';
	chrome.stderr.on('data', (part) => {
		text += part;
		const found = text.match(/DevTools listening on ws:\/\/[^:]+:(\d+)/);
		if (found) done(found[1]);
	});
	chrome.on('exit', () => fail(new Error('Chrome ended: ' + text.slice(-500))));
});
const rest = (ms) => new Promise((done) => setTimeout(done, ms));
let page;
for (let i = 0; !page && i < 50; i++) {
	await rest(200);
	page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((tab) => tab.type === 'page');
}
const socket = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((done) => (socket.onopen = done));
let count = 0;
const waiting = new Map();
socket.onmessage = ({ data }) => {
	const message = JSON.parse(data);
	waiting.get(message.id)?.(message.result ?? message.error);
};
const send = (method, params = {}) => new Promise((done) => {
	waiting.set(++count, done);
	socket.send(JSON.stringify({ id: count, method, params }));
});
const ask = async (expression) => (await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })).result?.value;
const wrong = [];
const check = async (where, seconds) => {
	const { level, top, starts } = await ask(`hear(${seconds})`);
	console.log(`${where}: level ${level.toFixed(3)}, highest ${top.toFixed(2)}, long sounds started ${starts}`);
	if (level < LEAST) wrong.push(`${where} is silent`);
	if (starts > STARTS) wrong.push(`${where}: a loop starts again and again`);
};

await send('Page.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1600, height: 900, deviceScaleFactor: 1, mobile: false });
await send('Page.addScriptToEvaluateOnNewDocument', { source: `(${listen})()` });
await send('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/` });
for (let i = 0; i < 600 && !(await ask("document.getElementById('ready')?.hidden === false")); i++) await rest(200);
// A real click: without one the browser allows no sound.
const at = JSON.parse((await ask("(() => { const box = document.getElementById('start').getBoundingClientRect(); return JSON.stringify([box.x + box.width / 2, box.y + box.height / 2]) })()")) ?? 'null');
if (!at) wrong.push('the page never got ready');
else {
	for (const type of ['mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x: at[0], y: at[1], button: 'left', clickCount: 1 });
	await rest(3000);
	await check('title', 8);
	const enter = { code: 'Enter', key: 'Enter', windowsVirtualKeyCode: 13 };
	await send('Input.dispatchKeyEvent', { type: 'keyDown', ...enter, text: '\r' });
	await rest(60);
	await send('Input.dispatchKeyEvent', { type: 'keyUp', ...enter });
	await rest(1000);
	await check('fight', 12);
}
console.log(wrong.length ? 'SOUND WRONG: ' + wrong.join('; ') : 'SOUND ok');
socket.close();
chrome.kill();
server.close();
await new Promise((done) => (chrome.exitCode === null && chrome.signalCode === null ? chrome.on('exit', done) : done()));
fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
process.exit(wrong.length ? 1 : 0);
