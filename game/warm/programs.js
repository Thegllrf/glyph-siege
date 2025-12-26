// The browser version draws with several hundred shader programs, and the engine compiles each one when it is
// first needed: up to a tenth of a second of standing picture every time. warmPrograms() compiles all of them side
// by side before the game starts, in the context the game will draw with. The engine then gets the finished ones.
// The list is recorded by tools/web_probe.mjs --record. What is missing there is compiled as before.
window.warmPrograms = async function (canvas, url, onProgress) {
	const answer = await fetch(url);
	if (!answer.ok) return 0;
	const { attributes, lines, programs } = await answer.json();
	const gl = canvas.getContext('webgl2', attributes); // The engine asks for the same and gets this one.
	if (!gl) return 0;
	const parallel = gl.getExtension('KHR_parallel_shader_compile');
	const text = (rows) => rows.map((row) => lines[row]).join('\n');
	const real = {};
	const calls = ['shaderSource', 'compileShader', 'getShaderParameter', 'attachShader', 'detachShader', 'linkProgram', 'transformFeedbackVaryings',
		'useProgram', 'deleteProgram', 'getProgramParameter', 'getProgramInfoLog', 'getUniformLocation', 'getUniformBlockIndex', 'uniformBlockBinding',
		'getActiveUniform', 'getActiveUniforms', 'getActiveUniformBlockParameter', 'getActiveUniformBlockName', 'getActiveAttrib', 'getAttribLocation',
		'bindAttribLocation', 'getFragDataLocation', 'getTransformFeedbackVarying', 'validateProgram', 'isProgram'];
	for (const name of calls) real[name] = gl[name].bind(gl);

	const build = (program, vertex, fragment, varyings, mode) => {
		for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
			const shader = gl.createShader(type);
			real.shaderSource(shader, source);
			real.compileShader(shader);
			real.attachShader(program, shader);
			gl.deleteShader(shader); // It goes with the program.
		}
		if (varyings) real.transformFeedbackVaryings(program, varyings, mode);
		real.linkProgram(program);
	};
	const key = (vertex, fragment, varyings) => `${vertex}\0${fragment}\0${varyings ?? ''}`;
	const ready = new Map();
	const waiting = [];
	const finish = (program) => {
		if (!real.getProgramParameter(program, gl.LINK_STATUS)) window.warmPrograms.failed = (window.warmPrograms.failed ?? 0) + 1;
	};
	for (const { vertex, fragment, varyings, mode, times } of programs) {
		const parts = [text(vertex), text(fragment), varyings];
		for (let i = 0; i < times; i++) {
			const program = gl.createProgram();
			build(program, ...parts, mode);
			waiting.push(program);
			const same = ready.get(key(...parts)) ?? [];
			ready.set(key(...parts), [...same, program]);
		}
		if (waiting.length % 20 === 0) await new Promise(requestAnimationFrame);
	}
	const total = waiting.length;
	const pause = () => new Promise((done) => setTimeout(done, 15));
	for (let since = performance.now(); waiting.length;) {
		if (parallel) {
			for (let i = waiting.length; i--;) if (real.getProgramParameter(waiting[i], parallel.COMPLETION_STATUS_KHR)) finish(waiting.splice(i, 1)[0]);
			if (waiting.length) await pause();
		} else {
			finish(waiting.pop());
			if (performance.now() - since > 30) await pause(since = performance.now());
		}
		onProgress?.(total - waiting.length, total);
	}

	// From here on the engine talks to these.
	gl.shaderSource = (shader, source) => { shader.source = source; };
	gl.compileShader = () => {};
	gl.getShaderParameter = (shader, what) => (what === gl.COMPILE_STATUS ? true : real.getShaderParameter(shader, what));
	gl.attachShader = (program, shader) => { (program.parts ??= {})[real.getShaderParameter(shader, gl.SHADER_TYPE)] = shader.source; };
	gl.detachShader = () => {};
	gl.transformFeedbackVaryings = (program, varyings, mode) => { program.varyings = varyings; program.mode = mode; };
	gl.linkProgram = (program) => {
		const parts = [program.parts[gl.VERTEX_SHADER], program.parts[gl.FRAGMENT_SHADER], program.varyings];
		program.parts = null;
		program.key = key(...parts);
		program.twin = ready.get(program.key)?.pop();
		if (!program.twin) {
			window.warmPrograms.missed = (window.warmPrograms.missed ?? 0) + 1;
			build(program, ...parts, program.mode);
		}
	};
	for (const name of calls.slice(calls.indexOf('useProgram'))) gl[name] = (program, ...rest) => real[name](program?.twin ?? program, ...rest);
	// A shader that is freed and loaded again would be compiled again: keep it.
	gl.deleteProgram = (program) => {
		if (!program?.key) return;
		ready.set(program.key, [...(ready.get(program.key) ?? []), program.twin ?? program]);
		program.key = null;
	};
	return total;
};
