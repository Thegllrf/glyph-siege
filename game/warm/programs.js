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
	const looks = [];
	const since = performance.now();
	for (const { vertex, fragment, varyings, mode, times, draws } of programs) {
		const parts = [text(vertex), text(fragment), varyings];
		for (let i = 0; i < times; i++) {
			const program = gl.createProgram();
			build(program, ...parts, mode);
			waiting.push(program);
			for (const draw of draws ?? []) if (varyings || draw.colors !== 'page') looks.push([program, draw, varyings, mode]);
			const same = ready.get(key(...parts)) ?? [];
			ready.set(key(...parts), [...same, program]);
		}
		if (waiting.length % 20 === 0) await new Promise(requestAnimationFrame);
	}
	const total = waiting.length + looks.length;
	const pause = () => new Promise((done) => setTimeout(done, 15));
	for (let last = performance.now(); waiting.length;) {
		if (parallel) {
			for (let i = waiting.length; i--;) if (real.getProgramParameter(waiting[i], parallel.COMPLETION_STATUS_KHR)) finish(waiting.splice(i, 1)[0]);
			if (waiting.length) await pause();
		} else {
			finish(waiting.pop());
			if (performance.now() - last > 30) await pause(last = performance.now());
		}
		onProgress?.(total - waiting.length - looks.length, total);
	}
	const compiled = performance.now();
	await drawOnce(gl, looks, (left) => onProgress?.(total - left, total));
	window.warmPrograms.spent = [compiled - since, performance.now() - compiled].map(Math.round); // For tools/web_probe.mjs.

	// From here on the engine talks to these.
	const create = gl.createShader.bind(gl);
	gl.createShader = (type) => Object.assign(create(type), { kind: type });
	gl.shaderSource = (shader, source) => { shader.source = source; };
	gl.compileShader = () => {};
	gl.getShaderParameter = (shader, what) => (what === gl.COMPILE_STATUS ? true : real.getShaderParameter(shader, what));
	gl.attachShader = (program, shader) => { (program.parts ??= {})[shader.kind] = shader.source; };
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
	answerStates(gl);
	return total;
};

// The driver finishes a program only when it is drawn for the first time with a layout of vertices, a blending and
// a kind of target. So everything is drawn once: one empty triangle into a target of 4 x 4 pixels.
async function drawOnce(gl, looks, onLeft) {
	gl.getExtension('EXT_color_buffer_float');
	gl.getExtension('EXT_color_buffer_half_float');
	const points = gl.createBuffer();
	gl.bindBuffer(gl.ARRAY_BUFFER, points);
	gl.bufferData(gl.ARRAY_BUFFER, 4096, gl.STATIC_DRAW);
	const block = gl.createBuffer();
	gl.bindBufferBase(gl.UNIFORM_BUFFER, 0, block);
	gl.bufferData(gl.UNIFORM_BUFFER, gl.getParameter(gl.MAX_UNIFORM_BLOCK_SIZE), gl.STATIC_DRAW);
	// One unit for each kind of texture, because two kinds may not share one.
	const flat = gl.TEXTURE_2D, cube = gl.TEXTURE_CUBE_MAP, stack = gl.TEXTURE_2D_ARRAY, solid = gl.TEXTURE_3D;
	const kinds = [[gl.SAMPLER_2D, flat], [gl.SAMPLER_CUBE, cube], [gl.SAMPLER_2D_ARRAY, stack], [gl.SAMPLER_3D, solid],
		[gl.SAMPLER_2D_SHADOW, flat, 1], [gl.SAMPLER_2D_ARRAY_SHADOW, stack, 1], [gl.SAMPLER_CUBE_SHADOW, cube, 1],
		[gl.UNSIGNED_INT_SAMPLER_2D, flat, 2], [gl.INT_SAMPLER_2D, flat, 3]];
	const formats = [[gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE], [gl.DEPTH_COMPONENT16, gl.DEPTH_COMPONENT, gl.UNSIGNED_SHORT],
		[gl.RGBA8UI, gl.RGBA_INTEGER, gl.UNSIGNED_BYTE], [gl.RGBA8I, gl.RGBA_INTEGER, gl.BYTE]];
	kinds.forEach(([, target, format = 0], unit) => {
		gl.activeTexture(gl.TEXTURE0 + unit);
		gl.bindTexture(target, gl.createTexture());
		if (target === stack || target === solid) gl.texStorage3D(target, 1, formats[format][0], 1, 1, 1);
		else gl.texStorage2D(target, 1, formats[format][0], 1, 1);
		gl.texParameteri(target, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
		gl.texParameteri(target, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
		if (format === 1) gl.texParameteri(target, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE);
	});
	const sampler = new Map(kinds.map(([type], unit) => [type, unit]));
	gl.activeTexture(gl.TEXTURE0 + kinds.length);

	const targets = new Map();
	const target = ({ colors, depth, stencil }) => {
		if (colors === 'page') return null;
		const name = JSON.stringify([colors, depth, stencil]);
		if (targets.has(name)) return targets.get(name);
		const buffer = gl.createFramebuffer();
		targets.set(name, buffer);
		gl.bindFramebuffer(gl.FRAMEBUFFER, buffer);
		const hang = (point, [format, samples]) => {
			const picture = gl.createRenderbuffer();
			gl.bindRenderbuffer(gl.RENDERBUFFER, picture);
			gl.renderbufferStorageMultisample(gl.RENDERBUFFER, samples, { [gl.RGBA]: gl.RGBA8, [gl.RGB]: gl.RGB8, [gl.DEPTH_COMPONENT]: gl.DEPTH_COMPONENT24 }[format] ?? format, 4, 4);
			gl.framebufferRenderbuffer(gl.FRAMEBUFFER, point, gl.RENDERBUFFER, picture);
		};
		colors.forEach((color, i) => color && hang(gl.COLOR_ATTACHMENT0 + i, color));
		gl.drawBuffers(colors.length ? colors.map((color, i) => (color ? gl.COLOR_ATTACHMENT0 + i : gl.NONE)) : [gl.NONE]);
		if (depth) hang(stencil ? gl.DEPTH_STENCIL_ATTACHMENT : gl.DEPTH_ATTACHMENT, depth);
		return buffer;
	};

	gl.viewport(0, 0, 4, 4);
	gl.vertexAttribI4ui(15, 0, 0, 0, 0); // The engine's colour of an instance, for what has none.
	const used = new Set();
	const written = [0, 1, 2, 3].map(() => gl.createBuffer()); // Particles do not draw but write into buffers.
	for (const buffer of written) {
		gl.bindBuffer(gl.TRANSFORM_FEEDBACK_BUFFER, buffer);
		gl.bufferData(gl.TRANSFORM_FEEDBACK_BUFFER, 4096, gl.DYNAMIC_COPY);
	}
	gl.bindBuffer(gl.TRANSFORM_FEEDBACK_BUFFER, null);
	for (let i = 0; i < looks.length; i++) {
		const [program, { mode, layout, blend, mask, ...kind }, varyings, split] = looks[i];
		gl.useProgram(program);
		if (!used.has(program)) {
			used.add(program);
			for (let u = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); u--;) {
				const { name, type, size } = gl.getActiveUniform(program, u);
				if (sampler.has(type)) gl.uniform1iv(gl.getUniformLocation(program, name), Array(size).fill(sampler.get(type)));
			}
		}
		gl.bindFramebuffer(gl.FRAMEBUFFER, target(kind));
		const vertices = gl.createVertexArray();
		gl.bindVertexArray(vertices);
		gl.bindBuffer(gl.ARRAY_BUFFER, points);
		for (const [at, size, type, normalized, whole, stride, divisor] of layout) {
			gl.enableVertexAttribArray(at);
			if (whole) gl.vertexAttribIPointer(at, size, type, stride, 0);
			else gl.vertexAttribPointer(at, size, type, normalized, stride, 0);
			gl.vertexAttribDivisor(at, divisor);
		}
		gl[blend ? 'enable' : 'disable'](gl.BLEND);
		if (blend) {
			gl.blendFuncSeparate(...blend.slice(0, 4));
			gl.blendEquationSeparate(...blend.slice(4));
		}
		gl.colorMask(...mask);
		if (varyings) {
			const buffers = split === gl.SEPARATE_ATTRIBS ? varyings.length : 1;
			for (let b = 0; b < buffers; b++) gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER, b, written[b]);
			gl.enable(gl.RASTERIZER_DISCARD);
			gl.beginTransformFeedback(mode);
			gl.drawArrays(mode, 0, 3);
			gl.endTransformFeedback();
			gl.disable(gl.RASTERIZER_DISCARD);
			for (let b = 0; b < buffers; b++) gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER, b, null);
		} else {
			gl.drawArraysInstanced(mode, 0, 3, 1);
		}
		gl.deleteVertexArray(vertices);
		if (i % 6 === 5 || i === looks.length - 1) { // Not faster than the card, so that the bar keeps moving.
			const done = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
			gl.flush();
			while (gl.getSyncParameter(done, gl.SYNC_STATUS) !== gl.SIGNALED) await new Promise((next) => setTimeout(next, 4));
			gl.deleteSync(done);
			onLeft(looks.length - 1 - i);
		}
	}

	// Leaves the context as a new one.
	gl.vertexAttrib4f(15, 0, 0, 0, 1);
	for (const program of used) {
		gl.useProgram(program);
		for (let u = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); u--;) {
			const { name, type, size } = gl.getActiveUniform(program, u);
			if (sampler.has(type)) gl.uniform1iv(gl.getUniformLocation(program, name), Array(size).fill(0));
		}
	}
	gl.useProgram(null);
	gl.bindVertexArray(null);
	gl.bindFramebuffer(gl.FRAMEBUFFER, null);
	gl.bindRenderbuffer(gl.RENDERBUFFER, null);
	for (const buffer of targets.values()) gl.deleteFramebuffer(buffer);
	gl.bindBuffer(gl.ARRAY_BUFFER, null);
	gl.bindBufferBase(gl.UNIFORM_BUFFER, 0, null);
	gl.deleteBuffer(points);
	for (const buffer of written) gl.deleteBuffer(buffer);
	gl.deleteBuffer(block);
	kinds.forEach(([, place], unit) => {
		gl.activeTexture(gl.TEXTURE0 + unit);
		gl.deleteTexture(gl.getParameter({ [flat]: gl.TEXTURE_BINDING_2D, [cube]: gl.TEXTURE_BINDING_CUBE_MAP, [stack]: gl.TEXTURE_BINDING_2D_ARRAY, [solid]: gl.TEXTURE_BINDING_3D }[place]));
	});
	gl.activeTexture(gl.TEXTURE0);
	gl.disable(gl.BLEND);
	gl.blendFunc(gl.ONE, gl.ZERO);
	gl.blendEquation(gl.FUNC_ADD);
	gl.colorMask(true, true, true, true);
	gl.viewport(0, 0, gl.canvas.width, gl.canvas.height);
	const error = gl.getError();
	if (error) console.warn('warm: GL error', error);
}

// Once in every picture Emscripten asks whether the scissor test is on, and the browser passes that on to the
// graphics card and waits until all drawing is done: 40 % of the working time of a picture. It is known here.
function answerStates(gl) {
	const on = new Map([gl.SCISSOR_TEST, gl.BLEND, gl.DEPTH_TEST, gl.STENCIL_TEST, gl.CULL_FACE].map((what) => [what, gl.isEnabled(what)]));
	const { enable, disable, getParameter } = gl;
	gl.enable = (what) => {
		if (on.has(what)) on.set(what, true);
		enable.call(gl, what);
	};
	gl.disable = (what) => {
		if (on.has(what)) on.set(what, false);
		disable.call(gl, what);
	};
	gl.getParameter = (what) => on.get(what) ?? getParameter.call(gl, what);
}
