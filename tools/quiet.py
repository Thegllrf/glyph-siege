#!/usr/bin/env python3
"""quiet.py /path/to/Godot <arguments>: runs Godot with full rendering but without any window (macOS).

Godot's embedded display draws off screen. It needs a debugger to talk to: a local socket swallows that talk
and tells it the size of the picture (--resolution), which the Compatibility renderer does not take by itself.
"""
import signal, socket, struct, subprocess, sys, threading
if len(sys.argv) < 2:
    sys.exit(__doc__)
words = sys.argv[2:]
wide, high = (words[words.index("--resolution") + 1] if "--resolution" in words else "1920x1080").split("x")

def text(s):
    raw = s.encode()
    return struct.pack("<II", 4, len(raw)) + raw + b"\0" * (-len(raw) % 4)

def array(*items):
    return struct.pack("<II", 28, len(items)) + b"".join(items)

size = struct.pack("<Iii", 6, int(wide), int(high))
message = array(text("embed:window_size"), struct.pack("<Ii", 2, 1), array(size))
listener = socket.create_server(("127.0.0.1", 0))

def swallow():
    link, _ = listener.accept()
    try:
        link.sendall(struct.pack("<I", len(message)) + message)
        while link.recv(65536):
            pass
    except OSError:
        pass

threading.Thread(target=swallow, daemon=True).start()
port = listener.getsockname()[1]
game = subprocess.Popen([sys.argv[1], "--embedded", "--remote-debug", f"tcp://127.0.0.1:{port}", "--ignore-error-breaks", *words])
for name in (signal.SIGTERM, signal.SIGINT):
    signal.signal(name, lambda *_: game.terminate())
code = game.wait()
sys.exit(code if code >= 0 else 128 - code)
