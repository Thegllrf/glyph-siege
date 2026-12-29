// Plays the world board in Chrome without a window: ends games, puts them on, takes them off, with the server on and off.
// Then the same page in other languages, chosen by the browser, on the cover and in the game.
// node tools/web_board.mjs <folder made by tools/web.py> [--shots=folder] [--server=server/board/local.mjs] [--only=link|desk|tongues|<size>]
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

const here = path.dirname(new URL(import.meta.url).pathname);
const [folder, ...rest] = process.argv.slice(2);
const flag = (name, other) => rest.find((word) => word.startsWith(`--${name}=`))?.slice(name.length + 3) ?? other;
const shots = flag('shots', '');
const script = flag('server', path.join(here, '../server/board/local.mjs'));
const sizes = { desk: [1440, 900], wide: [1920, 960], iphone: [844, 340], iphonemax: [932, 430], ipad: [1024, 700] };
const pause = (ms) => new Promise((done) => setTimeout(done, ms));
let wrong = 0;
const check = (good, what, seen = '') => {
	if (!good) wrong++;
	console.log(`${good ? 'ok   ' : 'WRONG'} ${what}${good ? '' : `: ${JSON.stringify(seen)}`}`);
};

// ---- The two servers ----

const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.jpg': 'image/jpeg' };
let deaf = false; // Then the board takes requests and never answers.
let asked = 0;
const boardPort = 20000 + (process.pid % 20000);
// Between the page and the server of the board: it can be cut off or fall silent.
const between = http.createServer((ask, answer) => {
	asked++;
	if (deaf) return;
	const onward = http.request({ port: boardPort, host: '127.0.0.1', path: ask.url, method: ask.method, headers: ask.headers }, (back) => {
		answer.writeHead(back.statusCode, back.headers);
		back.pipe(answer);
	});
	onward.on('error', () => answer.destroy());
	ask.pipe(onward);
});
await new Promise((done) => between.listen(0, '127.0.0.1', done));
let board;
async function boardOn(fill = 60) {
	board = spawn(process.execPath, [script, `--port=${boardPort}`, '--free', `--fill=${fill}`], { stdio: ['ignore', 'pipe', 'inherit'] });
	await new Promise((done) => board.stdout.once('data', done));
}
const server = http.createServer((ask, answer) => {
	const name = decodeURIComponent(new URL(ask.url, 'http://x').pathname);
	if (name === '/') {
		const page = fs.readFileSync(path.join(folder, 'index.html'), 'utf8')
			.replace(/const BOARD = '[^']*'/, `const BOARD = 'http://127.0.0.1:${between.address().port}/api/board'`)
			.replace("await engine.preloadFile(buffer, 'index.pck')", "$&\nawait engine.preloadFile('/probe.gd', '/probe.gd')")
			.replace("args: ['--main-pack', 'index.pck']", "args: ['--main-pack', 'index.pck', '-s', '/probe.gd']");
		return void answer.writeHead(200, { 'Content-Type': 'text/html' }).end(page);
	}
	const file = name === '/probe.gd' ? path.join(here, 'web_board.gd') : path.join(folder, path.normalize(name));
	if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) return void answer.writeHead(404).end();
	answer.writeHead(200, { 'Content-Type': types[path.extname(file)] ?? 'application/octet-stream', 'Content-Length': fs.statSync(file).size });
	fs.createReadStream(file).pipe(answer);
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));

// ---- Chrome ----

const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'web-board-'));
const chrome = spawn(process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--remote-debugging-port=0',
	`--user-data-dir=${profile}`, '--no-first-run', '--no-default-browser-check', '--mute-audio', ...(process.platform === 'darwin' ? ['--use-angle=metal'] : []), 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
process.on('exit', () => { chrome.kill(); board?.kill(); });
const address = await new Promise((done) => {
	let text = '';
	chrome.stderr.on('data', (part) => {
		text += part;
		const found = text.match(/DevTools listening on (ws:\S+)/);
		if (found) done(found[1]);
	});
});

/** A connection to the browser or to one page: `send` a command, `heard` gets what comes by itself. */
async function connect(to, heard = () => {}) {
	const socket = new WebSocket(to);
	await new Promise((done) => (socket.onopen = done));
	let count = 0;
	const waiting = new Map();
	socket.onmessage = ({ data }) => {
		const message = JSON.parse(data);
		if (message.id) waiting.get(message.id)?.(message.result ?? message.error);
		else heard(message);
	};
	return (method, params = {}) => new Promise((done) => {
		waiting.set(++count, done);
		socket.send(JSON.stringify({ id: count, method, params }));
	});
}
const browser = await connect(address);

/** `reads`: the languages the browser is set to, as in 'de-AT,en'. Without them the page speaks Chinese. */
async function open(size, end = '', reads = '') {
	const [wide, high] = sizes[size];
	const phone = size.startsWith('i');
	const said = [];
	// Everybody is a player of their own, with an empty store.
	const { browserContextId } = await browser('Target.createBrowserContext');
	const { targetId } = await browser('Target.createTarget', { url: 'about:blank', browserContextId });
	const send = await connect(`ws://${new URL(address).host}/devtools/page/${targetId}`, (message) => {
		if (message.method === 'Runtime.consoleAPICalled') said.push(message.params.args.map((a) => a.value ?? a.description).join(' '));
		if (message.method === 'Runtime.exceptionThrown') said.push('EXCEPTION ' + message.params.exceptionDetails.exception?.description);
	});
	const see = async (expression) => {
		const { result, exceptionDetails } = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
		return exceptionDetails ? 'EXCEPTION ' + exceptionDetails.exception?.description : result?.value;
	};
	const until = async (expression, seconds = 10) => {
		for (let i = 0; i < seconds * 20; i++) {
			if ((await see(expression)) === true) return true;
			await pause(50);
		}
		return false;
	};
	const at = (id) => see(`(() => { const box = document.querySelector('${id}').getBoundingClientRect(); return [box.x + box.width / 2, box.y + box.height / 2] })()`);
	// A real press at the place of the thing: whatever lies over it gets the press.
	const press = async (id) => {
		const [x, y] = Array.isArray(id) ? id : await at(id);
		if (phone) {
			await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
			await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
		} else for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: 1 });
		await pause(150);
	};
	const key = async (code, text = '') => {
		const event = { code, key: text || code, windowsVirtualKeyCode: { Enter: 13, Escape: 27, Space: 32, Tab: 9, KeyM: 77, KeyO: 79, KeyR: 82, KeyE: 69, KeyW: 87 }[code] };
		await send('Input.dispatchKeyEvent', { type: 'keyDown', ...event, text: code === 'Enter' ? '\r' : text });
		await send('Input.dispatchKeyEvent', { type: 'keyUp', ...event });
		await pause(60);
	};
	const shot = async (name) => {
		if (shots) fs.writeFileSync(path.join(shots, `${size}-${name}.png`), Buffer.from((await send('Page.captureScreenshot', { format: 'png' })).data, 'base64'));
	};
	const play = async (line, then = "document.getElementById('rank').className !== ''") => {
		const before = said.filter((one) => one.startsWith('DID')).length;
		await see(`window.probeDo = ${JSON.stringify(line)}`);
		for (let i = 0; i < 600 && said.filter((one) => one.startsWith('DID')).length === before; i++) await pause(50);
		return until(then, 15);
	};
	await send('Runtime.enable');
	await send('Page.enable');
	await send('Emulation.setDeviceMetricsOverride', { width: wide, height: high, deviceScaleFactor: phone ? 2 : 1, mobile: phone });
	const agent = phone ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1' : await see('navigator.userAgent');
	if (phone) await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
	await send('Emulation.setUserAgentOverride', { userAgent: agent, acceptLanguage: reads || 'zh-CN' });
	await send('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/${end}` });
	const there = await until("document.getElementById('ready')?.hidden === false", 90);
	return { there, see, until, press, key, shot, play, said, send, close: () => browser('Target.closeTarget', { targetId }) };
}

const REPORT = "document.getElementById('rank').className === 'report' && !document.getElementById('rank').hidden";
const TITLE = "document.getElementById('rank').className === 'title' && !document.getElementById('rank').hidden";
const GONE = "document.getElementById('rank').hidden";
const text = (id) => `document.querySelector('${id}').innerText.replace(/\\s+/g, ' ').trim()`;

// ---- One player on a computer, from beginning to end ----

async function computer() {
	const tab = await open('desk');
	const { see, until, press, key, shot, play } = tab;
	check(tab.there, 'the page is ready');
	check(await see("document.readyState === 'complete' && !document.querySelector('[data-cf-beacon]')"), 'a test is not counted as a visit');
	const quiet = asked;
	await shot('cover');
	await press('#look');
	check(await until("document.querySelectorAll('#rows li').length === 50"), 'the cover shows 50 rows', await see(text('#sheet')));
	await shot('cover-board');
	await key('Escape');
	check(await until("!document.getElementById('sheet').open"), 'Esc closes the sheet');
	check(asked === quiet + 1, 'the board was asked once, and only when it was opened', asked - quiet);
	await press('#start');
	check(await until(TITLE), 'a button on the title');
	await pause(1500);
	await shot('title');
	await play('setup', GONE);
	check(await see(GONE), 'none over the settings');
	await play('back', TITLE);
	await press('#rank');
	await press('#modes button:nth-child(2)');
	check(await until("document.querySelectorAll('#rows li').length === 50 && document.querySelector('#modes [aria-pressed=true]').value === 'write'"), 'the second list');
	await shot('board-write');
	await press('#shut');
	check(await see("document.activeElement.id") === 'canvas', 'the keys go to the game again', await see('document.activeElement.id'));

	await play('fight', GONE);
	check(await see(GONE), 'no button in the fight');
	await play('title', TITLE);
	check(await until(TITLE), 'a game that was given up has none either');

	await play('siege 0 0 0 7 25', REPORT);
	check(await until(REPORT), 'a button on the report');
	await pause(2500);
	await shot('report');
	await press('#rank');
	check((await see(text('#mine'))).includes('普通 · 第 1 回合没守住 · 击破 7'), 'the result in words', await see(text('#mine')));
	check(await see("document.activeElement.id") === 'nick', 'the field has the keys');
	for (const [code, sign] of [['KeyW', 'w'], ['Space', ' '], ['KeyM', 'm'], ['KeyR', 'r'], ['KeyE', 'e']]) await key(code, sign);
	check(await see("document.getElementById('nick').value") === 'w mre', 'letters and space go into the field', await see("document.getElementById('nick').value"));
	await pause(600);
	check(await see(REPORT), 'and R does not begin a new game');
	await see("document.getElementById('nick').value = ''");
	await key('Enter');
	check((await see(text('#why'))).includes('先起个名字'), 'no name, no result', await see(text('#why')));
	await see("document.getElementById('nick').value = '<b>x</b>'");
	await key('Enter');
	check(await until("document.getElementById('why').innerText.includes('以汉字、字母或数字开头')"), 'the server says what is wrong with a name', await see(text('#sheet')));
	await see("document.getElementById('nick').value = 'a<img src=x>'");
	await shot('sheet');
	await press('#send');
	check(await until("document.getElementById('placed').innerText.startsWith('世界第 61 名')"), 'the last of 61', await see(text('#placed')));
	check(await until("document.querySelector('#rows li.mine.far span')?.textContent === 'a<img src=x>' && !document.querySelector('#rows img')"), 'the own row below the 50, its name only text', await see("document.getElementById('rows').lastChild.outerHTML"));
	await shot('placed-last');
	const key1 = await see("JSON.parse(localStorage.getItem('battle-board')).key");
	check(/^[0-9a-f]{32}$/.test(key1), 'a key of 32 signs is kept', key1);
	await press('#rename');
	await see("document.getElementById('nick').value = '小雨'");
	await key('Enter');
	check(await until("document.querySelector('#rows li.mine span')?.textContent === '小雨'"), 'another name', await see(text('#sheet')));
	await key('Escape');
	await pause(200);
	check(await see(`${REPORT} && document.getElementById('rank').innerText === '世界第 61 名'`), 'the button says the place', await see(text('#rank')));
	check(await see("document.activeElement.id") === 'canvas', 'the keys go to the game');
	await key('KeyR', 'r'); // Begins again.
	check(await until(GONE), 'the button goes with the report');
	await pause(500);
	await play('title', TITLE);

	await play('siege 1 2 10 1234 610', REPORT);
	await pause(2500);
	await shot('report-won');
	await press('#rank');
	check(await until("document.querySelector('#rows li.mine em')?.textContent === '炼狱 · 守到第 10 回合 · 击破 1234'"), 'one press with a known name, and the better result is there', await see(text('#sheet')));
	const before = await see(text('#placed'));
	await shot('placed');
	await key('Escape');
	await play('on', REPORT);
	check(await see(text('#rank')) === '上世界榜', 'the endless rounds make a new result', await see(text('#rank')));
	await press('#rank');
	check(await until("document.querySelector('#rows li.mine em')?.textContent === '炼狱 · 守到第 12 回合 · 击破 1934'"), 'which is better still', await see(text('#sheet')));
	console.log(`      ${before} -> ${await see(text('#placed'))}`);
	await key('Escape');
	await play('title', TITLE);

	await play('siege 0 0 2 80 100', REPORT);
	await press('#rank');
	check(await until("document.getElementById('placed').innerText.includes('没超过你以前的成绩')"), 'a worse one changes nothing', await see(text('#placed')));
	await key('Escape');
	await play('title', TITLE);

	board.kill();
	await play('train 0 2 87 95', REPORT);
	await pause(500);
	await shot('report-train');
	await press('#rank');
	check(await until("document.getElementById('trouble').hidden === false"), 'the server is off: one sentence and another try', await see(text('#sheet')));
	check(await see(text('#trouble')) === '连不上世界榜。 再试一次', 'in these words', await see(text('#trouble')));
	await shot('off');
	await key('Escape');
	check(await see(REPORT), 'the game does not mind');
	await boardOn();
	deaf = true;
	await press('#rank');
	const since = Date.now();
	check(await until("document.getElementById('trouble').hidden === false", 12), 'the server is silent: the same');
	check(Math.abs(Date.now() - since - 8000) < 1000, 'after 8 seconds', Date.now() - since);
	deaf = false;
	await press('#retry');
	check(await until("document.querySelector('#rows li.mine em')?.textContent === '打到第 2 关 · 击破 87'"), 'and the next try works', await see(text('#sheet')));
	await press('#off');
	await shot('off-ask');
	await press('#stay');
	check(await see("document.getElementById('off').innerText") === '从榜上撤下我', 'the player may think again');
	await press('#off');
	await press('#off');
	check(await until("document.getElementById('small').innerText === '已经撤下了。' && document.querySelectorAll('#rows li').length === 50 && !document.querySelector('#rows li.mine')"), 'taken off', await see(text('#sheet')));
	check(!(await see("localStorage.getItem('battle-board')")).includes('key'), 'the key is gone, the name stays', await see("localStorage.getItem('battle-board')"));
	await key('Escape');
	check(await see(text('#rank')) === '上世界榜', 'the game can go on the board again');
	await play('title', TITLE);
	await play('write 1 3 300 151', REPORT);
	await pause(500);
	await shot('report-write');
	await press('#rank');
	check(await until("document.querySelector('#rows li.mine em')?.textContent === '2 分 31 秒通关'"), 'minutes and seconds', await see(text('#sheet')));
	await shot('placed-write');
	const errors = tab.said.filter((one) => /EXCEPTION|SCRIPT ERROR|USER ERROR/.test(one));
	check(!errors.length, 'no error on the way', errors);
	await tab.close();
}

// ---- The other sizes: nothing covers anything ----

async function look(size) {
	const tab = await open(size);
	const { see, until, press, shot, play } = tab;
	await shot('cover');
	await press('#look');
	await until("document.querySelectorAll('#rows li').length === 50");
	await shot('cover-board');
	await press('#shut');
	await press('#start');
	await until(TITLE);
	await pause(1500);
	await shot('title');
	await play('siege 0 2 7 456 420', REPORT);
	await pause(2500);
	await shot('report');
	await press('#rank');
	check(await until("!document.getElementById('enter').hidden"), `${size}: the sheet opens`);
	await shot('sheet');
	await press('#nick');
	check(await see("document.activeElement.id") === 'nick', `${size}: the field takes a finger`);
	await tab.send('Input.insertText', { text: '小雨' });
	if (size.startsWith('iphone')) { // As small as the keyboard leaves it.
		await see("Object.defineProperty(visualViewport, 'height', {configurable: true, get: () => 132}); fit()");
		await shot('keyboard');
		const box = JSON.parse(await see("JSON.stringify(document.getElementById('enter').getBoundingClientRect())"));
		check(box.bottom <= 132, `${size}: name and button stand above the keyboard`, box);
		await see("delete visualViewport.height; fit()");
	}
	await press('#send');
	check(await until("document.querySelector('#rows li.mine span')?.textContent === '小雨'"), `${size}: on the board`, await see(text('#sheet')));
	await shot('placed');
	await press('#shut');
	await play('title', TITLE);
	await play('siege 1 1 10 900 600', REPORT);
	await pause(2500);
	await shot('report-won');
	await play('title', TITLE);
	for (const kind of ['write 1 3 300 171', 'train 0 2 87 95']) {
		await play(kind, REPORT);
		await pause(500);
		await shot('report-' + kind.split(' ')[0]);
		await play('title', TITLE);
	}
	const errors = tab.said.filter((one) => /EXCEPTION|SCRIPT ERROR|USER ERROR/.test(one));
	check(!errors.length, `${size}: no error on the way`, errors);
	await tab.close();
}

/** The button of the hall leads to an address that ends in #board. */
async function link() {
	const { see, until, press, said, close } = await open('iphone', '#board');
	check(await until("document.getElementById('sheet').open && document.querySelectorAll('#rows li').length === 50"), 'the address with #board opens the board', await see(text('#sheet')));
	await press('#shut');
	await press('#start');
	check(await until(TITLE), 'the game starts after it', said);
	await close();
}

/** Somebody who reads no Chinese: the browser decides first, then the menu on the cover, then the page of languages in the game. */
async function tongues() {
	const chinese = "[...document.querySelectorAll('#cover *, #sheet *, #turn *')].filter((box) => !box.childElementCount && !box.closest('h1') && !box.closest('#rows span, #rows i') && box.tagName !== 'KBD' && /[\\u4e00-\\u9fff]/.test(box.textContent)).map((box) => box.textContent)";
	const outside = "[...document.querySelectorAll('#rank, #tongue, #way a, #ready button, #sheet button, #placed')].filter((box) => { const { left, right, width } = box.getBoundingClientRect(); return width && (left < 0 || right > innerWidth) || box.scrollWidth > box.clientWidth + 1 && box.clientWidth }).map((box) => box.textContent)";
	const choose = (code) => `(() => { const menu = document.querySelector('#tongue select'); menu.value = '${code}'; menu.dispatchEvent(new Event('change')) })()`;
	for (const [size, reads, first, then, last] of [['desk', 'de-AT,en', 'de', 'ru', 'fr'], ['iphone', 'sv,ko-KR,en', 'ko', 'de', 'ja'], ['iphonemax', 'en-US,zh-TW', 'zh-Hant', 'ru', 'en']]) {
		const tab = await open(size, '', reads);
		const { see, until, press, shot, play, said } = tab;
		const speaks = async () => { await play('tongue', 'true'); return said.findLast((one) => one.startsWith('SPEAKS')); };
		const page = () => see("[document.documentElement.lang, battle.tongue, document.querySelector('#tongue select').value].join()");
		check((await page()) === `${first},${first},${first}`, `${size}: a browser set to ${reads} gets ${first}`, await page());
		check((await speaks()) === `SPEAKS ${first}`, 'and so does the game', said.at(-2));
		await shot(`cover-${first}`);
		await see(choose(then));
		check((await page()) === `${then},${then},${then}`, `${size}: the menu on the cover changes it to ${then}`, await page());
		check(!(await see(chinese)).length, 'nothing on the page is left in Chinese', await see(chinese));
		check((await speaks()) === `SPEAKS ${then}`, 'the game behind the cover follows', said.at(-2));
		check(!(await see(outside)).length, 'nothing runs out', await see(outside));
		await shot(`cover-${then}`);
		await press('#start');
		check(await until(TITLE), 'the button on the title');
		check(await see("document.querySelector('#tongue').getBoundingClientRect().width === 0"), 'the menu is gone with the cover');
		await pause(1500);
		await shot(`title-${then}`);
		await play('siege 0 2 7 456 420', REPORT);
		await pause(2500);
		await shot(`report-${then}`);
		await press('#rank');
		await see("document.getElementById('nick').value = 'Ada'");
		await press('#send');
		await until("document.querySelector('#rows li.mine')");
		check(!(await see(chinese)).length, 'nor in the board', await see(chinese));
		check(!(await see(outside)).length, 'and nothing runs out there', await see(outside));
		await shot(`placed-${then}`);
		await press('#shut');
		await play('title', TITLE);
		await play(`speak ${last}`, `battle.tongue === '${last}'`);
		check((await page()) === `${last},${last},${last}`, `${size}: the game changes the page to ${last}`, await page());
		check(await see("localStorage.getItem('battle-tongue')") === last, 'which remembers it');
		await pause(1000);
		await shot(`title-${last}`);
		check(!/[\u4e00-\u9fff]/.test(await see('document.title')) || last === 'ja', 'the title of the page too', await see('document.title'));
		const errors = said.filter((one) => /EXCEPTION|SCRIPT ERROR|USER ERROR/.test(one));
		check(!errors.length, `${size}: no error on the way`, errors);
		await tab.close();
	}
	const asked = await open('desk', '?lang=en', 'zh-CN');
	check(await asked.see("[document.documentElement.lang, localStorage.getItem('battle-tongue')].join()") === 'en,', '?lang=en in the address is English for this once');
	await asked.close();
}

await boardOn();
const only = flag('only', '');
if (!only || only === 'link') await link();
if (!only || only === 'desk') await computer();
if (!only || only === 'tongues') await tongues();
for (const size of Object.keys(sizes)) if (size !== 'desk' && (!only || only === size)) await look(size); // Four games at once can starve one of them.
console.log(wrong ? `BOARD WRONG: ${wrong}` : 'BOARD ok');
process.exit(wrong ? 1 : 0);
