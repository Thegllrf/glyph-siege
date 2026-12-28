// Plays an export for the browser in Chrome and prints what the game measures.
// node tools/web_probe.mjs <folder made by tools/web.py> [--size=1600x900] [--uncapped] [--profile=file] [--mark] [--shot=file.png] [--script=file.gd] [--looks] [--gpu]
//   [--hidden: without a window, also while the screen sleeps; use it with --uncapped] [--phone: touch, small, as an iPhone] [words for web_probe.gd]
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

function watch(cold) {
	const count = { links: 0, blocked: 0, programs: new Map(), attributes: null, round: window.probeRound };
	window.shaders = count;
	if (window.probeGpu) {
		// Milliseconds of the graphics card for each picture, printed after every TIME line of the game.
		let clock, gl;
		const spent = [], open = [];
		const plainFrame = window.requestAnimationFrame.bind(window);
		window.requestAnimationFrame = (call) => plainFrame((now) => {
			gl ??= window.probeContext;
			clock ??= gl?.getExtension('EXT_disjoint_timer_query_webgl2');
			while (open.length && gl.getQueryParameter(open[0], gl.QUERY_RESULT_AVAILABLE)) {
				spent.push(gl.getQueryParameter(open[0], gl.QUERY_RESULT) / 1e6);
				gl.deleteQuery(open.shift());
			}
			const query = clock && open.length < 8 ? gl.createQuery() : null;
			if (query) gl.beginQuery(clock.TIME_ELAPSED_EXT, query);
			call(now);
			if (query) {
				gl.endQuery(clock.TIME_ELAPSED_EXT);
				open.push(query);
			}
		});
		const plainLog = console.log.bind(console);
		console.log = (...words) => {
			plainLog(...words);
			if (!String(words[0]).startsWith('TIME')) return;
			const all = spent.splice(0).sort((a, b) => a - b);
			plainLog(`     graphics card: ${clock ? `median ${all[all.length >> 1]?.toFixed(2)} ms, p90 ${all[Math.floor(all.length * 0.9)]?.toFixed(2)}, worst ${all.at(-1)?.toFixed(1)}, pictures ${all.length}` : 'no clock'}`);
		};
	}
	const gl = WebGL2RenderingContext.prototype;
	const timed = (name) => {
		const real = gl[name];
		gl[name] = function (...args) {
			const since = performance.now();
			const answer = real.apply(this, args);
			count.blocked += performance.now() - since;
			return answer;
		};
	};
	const open = HTMLCanvasElement.prototype.getContext;
	HTMLCanvasElement.prototype.getContext = function (kind, attributes) {
		if (kind === 'webgl2' && attributes) count.attributes ??= { ...attributes };
		const context = open.call(this, kind, attributes);
		if (kind === 'webgl2') window.probeContext ??= context;
		return context;
	};
	const real = { source: gl.shaderSource, attach: gl.attachShader, link: gl.linkProgram, feedback: gl.transformFeedbackVaryings };
	const create = gl.createShader;
	gl.createShader = function (type) {
		return Object.assign(create.call(this, type), { kind: type });
	};
	gl.shaderSource = function (shader, text) {
		shader.text = text;
		if (cold) text = text.replace(/void main\(\)\s*\{/, (head) => head + (shader.kind === this.VERTEX_SHADER ? `gl_PointSize = ${cold}.5;` : `if (gl_FragCoord.x == -${cold}.5) discard;`));
		return real.source.call(this, shader, text);
	};
	gl.attachShader = function (program, shader) {
		(program.texts ??= [])[shader.kind === this.VERTEX_SHADER ? 0 : 1] = shader.text;
		return real.attach.call(this, program, shader);
	};
	gl.transformFeedbackVaryings = function (program, varyings, mode) {
		Object.assign(program, { feedback: varyings, feedbackMode: mode });
		return real.feedback.call(this, program, varyings, mode);
	};
	gl.linkProgram = function (program) {
		count.links++;
		const key = JSON.stringify([...program.texts, program.feedback ?? null, program.feedbackMode ?? null]);
		if (!count.programs.has(key)) count.programs.set(key, { alive: 0, times: 0, rounds: [], draws: new Map() });
		program.entry = count.programs.get(key);
		program.uses = 0;
		real.link.call(this, program);
		if (!window.probeRecords || program.entry.uniforms) return;
		const each = (what, call) => Array.from({ length: this.getProgramParameter(program, what) }, (_, i) => call(i));
		program.entry.uniforms = each(this.ACTIVE_UNIFORMS, (i) => this.getActiveUniform(program, i)).map(({ name, type, size }) => `${name} ${type} ${size}`);
		program.entry.blocks = each(this.ACTIVE_UNIFORM_BLOCKS, (i) => this.getActiveUniformBlockName(program, i));
	};
	// The engine uses a program once when it links it. Whether it ever draws with it shows the second time.
	const use = (program) => {
		if (!program?.entry || ++program.uses !== 2) return;
		const { entry } = program;
		entry.times = Math.max(entry.times, ++entry.alive);
		// tour=3 of web_probe.gd says which round it plays.
		if (count.round !== undefined && entry.alive > entry.rounds.length) entry.rounds.push(count.round);
	};
	const drop = gl.deleteProgram;
	gl.deleteProgram = function (program) {
		if (program?.uses > 1) program.entry.alive--;
		return drop.call(this, program);
	};
	// The driver finishes a program when it is first drawn with a new vertex layout, blending or kind of target.
	const now = { blend: false, func: [1, 0, 1, 0], sum: [32774, 32774], mask: [true, true, true, true] };
	const ids = new WeakMap();
	let next = 1;
	const id = (thing) => (thing ? ids.get(thing) ?? (ids.set(thing, next), next++) : 0);
	const after = (name, note) => {
		const plain = gl[name];
		gl[name] = function (...args) {
			note.call(this, ...args);
			return plain.apply(this, args);
		};
	};
	if (window.probeRecords || window.probeLooks) {
		after('useProgram', (program) => { now.program = program; use(program); });
		after('getAttribLocation', (program) => { program.uses = 1; use(program); }); // One of Emscripten's own.
		after('bindVertexArray', (layout) => { now.layout = layout; });
		after('bindFramebuffer', (target, buffer) => { if (target !== 36008) now.target = buffer; });
		after('enable', (what) => { if (what === 3042) now.blend = true; });
		after('disable', (what) => { if (what === 3042) now.blend = false; });
		after('blendFunc', (a, b) => { now.func = [a, b, a, b]; });
		after('blendFuncSeparate', (...all) => { now.func = all; });
		after('blendEquation', (a) => { now.sum = [a, a]; });
		after('blendEquationSeparate', (...all) => { now.sum = all; });
		after('colorMask', (...all) => { now.mask = all; });
		const formats = new WeakMap();
		const bound = {};
		after('bindTexture', (target, texture) => { bound[target] = texture; });
		after('bindRenderbuffer', (target, buffer) => { bound.buffer = buffer; });
		const image = (target) => bound[target >= 34069 && target <= 34074 ? 34067 : target];
		after('texImage2D', (target, level, format) => { if (level === 0 && image(target)) formats.set(image(target), [format, 0]); });
		after('texImage3D', (target, level, format) => { if (level === 0 && image(target)) formats.set(image(target), [format, 0]); });
		after('texStorage2D', (target, levels, format) => { formats.set(image(target), [format, 0]); });
		after('texStorage3D', (target, levels, format) => { formats.set(image(target), [format, 0]); });
		after('renderbufferStorage', (target, format) => { formats.set(bound.buffer, [format, 0]); });
		after('renderbufferStorageMultisample', (target, samples, format) => { formats.set(bound.buffer, [format, samples]); });
		const drawn = new Set();
		const look = function (mode) {
			if (!now.program?.entry) return;
			const key = [id(now.program), id(now.layout), id(now.target), now.blend, now.func, now.sum, now.mask, mode].join();
			if (drawn.has(key)) return;
			drawn.add(key);
			const part = (point) => formats.get(this.getFramebufferAttachmentParameter(36009, point, 36049)) ?? null;
			const colors = now.target ? this.getParameter(this.DRAW_BUFFER0) === 0 ? [] : [0, 1, 2, 3].map((i) => (this.getParameter(this.DRAW_BUFFER0 + i) ? part(36064 + i) : null)).filter((f, i, all) => all.slice(i).some(Boolean)) : 'page';
			const layout = [];
			for (let i = 0; i < 16; i++) {
				const get = (what) => this.getVertexAttrib(i, what);
				if (get(34338)) layout.push([i, get(34339), get(34341), get(34922), get(35069), get(34340), get(35070)]);
			}
			const draw = JSON.stringify({ mode, layout, blend: now.blend ? [...now.func, ...now.sum] : null, mask: now.mask, colors,
				depth: now.target ? part(36096) : null, stencil: now.target ? part(36128) : null });
			if (!now.program.entry.draws.has(draw)) now.program.entry.draws.set(draw, count.round);
		};
		if (window.probeLooks) for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) {
			const plain = gl[name];
			gl[name] = function (...args) {
				const key = [id(now.program), id(now.layout), id(now.target), now.blend, now.func, now.sum, now.mask, args[0]].join();
				if (drawn.has(key)) return plain.apply(this, args);
				drawn.add(key);
				this.getError();
				const since = performance.now();
				plain.apply(this, args);
				this.getError();
				const spent = performance.now() - since;
				if (spent > 25) console.log(`FIRST DRAW ${spent.toFixed(0)} ms: ${name} ${key} feedback ${now.program?.feedback ?? 'no'} | ${(now.program?.texts?.[1] ?? '').split('\n').filter((l) => /^(uniform|#define|layout)/.test(l)).slice(0, 16).join(' ')}`);
			};
		}
		else for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) after(name, look);
	}
	for (const name of ['getShaderParameter', 'getProgramParameter', 'getUniformLocation', 'getUniformBlockIndex', 'compileShader', 'useProgram']) timed(name);
	let last = 0;
	setInterval(() => {
		if (count.links === last) return;
		last = count.links;
		console.log(`programs ${count.links}, ${count.programs.size} different, blocked ${(count.blocked / 1000).toFixed(1)} s, not warm ${window.warmPrograms?.missed ?? 0}`);
	}, 1000);
	// The list for game/warm/programs.js. Shaders share most of their pieces between two empty lines.
	count.list = () => {
		const pieces = new Map();
		const rows = (text) => text.split('\n\n').map((piece) => pieces.get(piece) ?? (pieces.set(piece, pieces.size), pieces.size - 1));
		const programs = [...count.programs].map(([key, { times, rounds, uniforms, blocks, draws }]) => {
			const [vertex, fragment, varyings, mode] = JSON.parse(key);
			return { vertex: rows(vertex), fragment: rows(fragment), varyings: varyings ?? undefined, mode: mode ?? undefined, times, rounds: rounds.length ? rounds : undefined, uniforms: uniforms.flatMap(rows), blocks: blocks.flatMap(rows), draws: [...draws].map(([draw, round]) => ({ ...JSON.parse(draw), round })) };
		});
		return JSON.stringify({ attributes: count.attributes, pieces: [...pieces.keys()], programs });
	};
}

// Adds what this run has seen to the list for game/warm/programs.js.
function record(file, seen) {
	const digest = new Function('window', fs.readFileSync(path.join(here, '../game/warm/programs.js'), 'utf8') + '\nreturn digest;')({});
	const pieces = new Map();
	const all = new Map();
	for (const list of [fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : { programs: [] }, seen]) {
		const rows = (old) => old.map((row) => pieces.get(list.pieces[row]) ?? (pieces.set(list.pieces[row], pieces.size), pieces.size - 1));
		for (const { vertex, fragment, varyings, mode, times, rounds, uniforms, blocks, draws } of list.programs) {
			const text = (all) => all.map((row) => list.pieces[row]).join('\n\n');
			const key = `${digest(text(vertex))} ${digest(text(fragment))} ${varyings ?? ''}`;
			const program = { key, vertex: rows(vertex), fragment: rows(fragment), varyings, mode, uniforms: rows(uniforms), blocks: rows(blocks) };
			const old = all.get(key);
			const looks = new Map();
			for (const { round, ...draw } of [...(old?.draws ?? []), ...(draws ?? [])]) {
				const look = JSON.stringify(draw);
				looks.set(look, Math.min(looks.get(look) ?? Infinity, round ?? Infinity));
			}
			const early = Array.from({ length: Math.max(rounds?.length ?? 0, old?.rounds?.length ?? 0) }, (_, i) => Math.min(rounds?.[i] ?? Infinity, old?.rounds?.[i] ?? Infinity));
			all.set(key, { ...program, times: Math.max(times, old?.times ?? 0), rounds: early.length ? early : undefined,
				draws: [...looks].map(([look, round]) => ({ ...JSON.parse(look), round: round === Infinity ? undefined : round })) });
		}
	}
	const text = JSON.stringify({ attributes: seen.attributes, pieces: [...pieces.keys()], programs: [...all.values()] });
	fs.writeFileSync(file, text);
	const upTo = [0, 1, 2, 3, 5, 10].map((last) => `${last}: ${[...all.values()].reduce((sum, one) => sum + (one.rounds ?? []).filter((round) => round <= last).length, 0)}`);
	console.log(`plain play up to round ${upTo.join(', ')}`);
	console.log(`${all.size} programs, ${[...all.values()].reduce((sum, one) => sum + one.draws.length, 0)} looks, ${(text.length / 1048576).toFixed(1)} MB in ${file}`);
}

const here = path.dirname(new URL(import.meta.url).pathname);
if (process.argv[2] === '--merge') { // --merge <list to write> <lists of single runs, the last one names the canvas>
	const [into, ...parts] = process.argv.slice(3);
	for (const part of parts) record(into, JSON.parse(fs.readFileSync(part, 'utf8')));
	process.exit();
}
const [folder, ...rest] = process.argv.slice(2);
const flag = (name, other) => (rest.find((w) => w.startsWith(`--${name}`)) ?? `=${other}`).split('=')[1] ?? true;
const words = rest.filter((w) => !w.startsWith('--'));
const phone = rest.includes('--phone');
const [wide, high] = String(flag('size', phone ? '844x390' : '1600x900')).split('x').map(Number);
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };

const server = http.createServer((ask, answer) => {
	const name = decodeURIComponent(new URL(ask.url, 'http://x').pathname);
	if (name === '/probe.html') {
		// The page that is handed out, with a script that plays put into the file system of the engine.
		const page = fs.readFileSync(path.join(folder, 'index.html'), 'utf8')
			.replace("await engine.preloadFile(buffer, 'index.pck')", "$&\nawait engine.preloadFile('/probe.gd', '/probe.gd')")
			.replace("args: ['--main-pack', 'index.pck']", `args: ${JSON.stringify(['--main-pack', 'index.pck', '-s', '/probe.gd', '--', ...words])}`)
			.replace("show('ready')\n", "$&\nconsole.log(`at ${(performance.now() / 1000).toFixed(1)} s: page ready, programs failed: ${window.warmPrograms?.failed ?? 0}, ms for compiling and drawing: ${window.warmPrograms?.spent}`); setTimeout(() => start(false), 200)\n")
			.replace('if (FILES.warm)', rest.includes('--unwarmed') ? 'if (false)' : '$&');
		answer.writeHead(200, { 'Content-Type': 'text/html' }).end(page);
		return;
	}
	const file = name === '/probe.gd' ? flag('script', path.join(here, 'web_probe.gd')) : path.join(folder, path.normalize(name));
	if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) return void answer.writeHead(404).end();
	answer.writeHead(200, { 'Content-Type': types[path.extname(file)] ?? 'application/octet-stream', 'Content-Length': fs.statSync(file).size });
	fs.createReadStream(file).pipe(answer);
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'web-probe-'));
const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', [
	`--user-data-dir=${profile}`, '--remote-debugging-port=0', '--no-first-run', '--no-default-browser-check', '--mute-audio', '--autoplay-policy=no-user-gesture-required',
	'--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--force-device-scale-factor=1',
	...(rest.includes('--hidden') ? ['--headless=new', '--use-angle=metal', '--enable-gpu'] : []),
	...(rest.includes('--uncapped') ? ['--disable-gpu-vsync', '--disable-frame-rate-limit'] : []),
	`--window-size=${wide},${high + 87}`, '--window-position=20,40', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
process.on('exit', () => chrome.kill());
process.on('SIGTERM', () => process.exit(1));
const address = await new Promise((done, fail) => {
	let text = '';
	chrome.stderr.on('data', (part) => {
		text += part;
		const found = text.match(/DevTools listening on (ws:\S+)/);
		if (found) done(found[1]);
	});
	chrome.on('exit', () => fail(new Error('Chrome ended: ' + text.slice(-500))));
});
const port = new URL(address).port;
let page;
for (let i = 0; !page && i < 50; i++) {
	await new Promise((done) => setTimeout(done, 200));
	page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page' && t.webSocketDebuggerUrl);
}
const socket = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((done, fail) => Object.assign(socket, { onopen: done, onerror: fail }));
let count = 0;
const waiting = new Map();
const send = (method, params = {}) => new Promise((done) => {
	waiting.set(++count, done);
	socket.send(JSON.stringify({ id: count, method, params }));
});
const started = Date.now();
const seen = new Map();
let finish;
const over = new Promise((done) => (finish = done));
const say = (text) => {
	seen.set(text, (seen.get(text) ?? 0) + 1);
	if (seen.get(text) <= 1) console.log(`${((Date.now() - started) / 1000).toFixed(1).padStart(6)}  ${text}`);
	if (text.includes('MARK profile') && rest.includes('--mark')) send('Profiler.start');
	if (text.trim() === 'DONE') finish();
};
socket.onmessage = ({ data }) => {
	const message = JSON.parse(data);
	if (message.id) waiting.get(message.id)?.(message.result ?? message.error);
	if (message.method === 'Runtime.consoleAPICalled') say(message.params.args.map((a) => a.value ?? a.description).join(' ').split('\n').slice(0, 3).join(' | '));
	if (message.method === 'Runtime.exceptionThrown') say('EXCEPTION ' + message.params.exceptionDetails.exception?.description?.split('\n')[0]);
};
await send('Runtime.enable');
await send('Page.enable');
await send('Emulation.setDeviceMetricsOverride', { width: wide, height: high, deviceScaleFactor: phone ? 2 : 1, mobile: phone });
if (phone) {
	await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
	await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1' });
}
if (flag('slow', '')) await send('Emulation.setCPUThrottlingRate', { rate: Number(flag('slow', 1)) });
await send('Profiler.enable');
await send('Profiler.setSamplingInterval', { interval: 500 });
// Counts the shader programs and the time they block. --cold makes every shader new to the caches of the
// browser and of the system, as on the machine of somebody who opens the page for the first time.
await send('Page.addScriptToEvaluateOnNewDocument', { source: `window.probeRecords = ${Boolean(flag('record', ''))}; window.probeRound = ${words.includes('tour=3') ? 0 : undefined}; window.probeLooks = ${rest.includes('--looks')}; window.probeGpu = ${rest.includes('--gpu')};(${watch})(${rest.includes('--cold') ? 1000 + (Date.now() % 9e6) : 0})` });
await send('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/probe.html` });
const limit = Number(flag('limit', 150)) * 1000;
if (flag('profile', '') && !rest.includes('--mark')) {
	await new Promise((done) => setTimeout(done, Number(flag('after', 0)) * 1000));
	await send('Profiler.start');
}
await Promise.race([over, new Promise((done) => setTimeout(() => done(console.log('time is up')), limit))]);
if (flag('profile', '')) {
	const { profile: taken } = await send('Profiler.stop');
	fs.writeFileSync(flag('profile', ''), JSON.stringify(taken));
}
if (flag('record', '')) {
	const { result } = await send('Runtime.evaluate', { expression: 'window.shaders.list()', returnByValue: true });
	record(flag('record', ''), JSON.parse(result.value));
}
if (flag('shot', '')) {
	const { data } = await send('Page.captureScreenshot', { format: 'png' });
	fs.writeFileSync(flag('shot', ''), Buffer.from(data, 'base64'));
}
for (const [text, times] of seen) if (times > 1) console.log(`${String(times).padStart(5)} x ${text.slice(0, 160)}`);
socket.close();
chrome.kill();
server.close();
await new Promise((done) => (chrome.exitCode === null ? chrome.on('exit', done) : done()));
fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
process.exit(0);
