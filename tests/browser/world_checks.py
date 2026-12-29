# SPDX-License-Identifier: AGPL-3.0-or-later
"""
Plays the web build and Haxen in headless Chrome and checks what the unit tests can't reach: keys, mouse, controllers, the
page around the game and the map editor. Build both first (devtools builds of build-js.hxml and haxen.hxml).

    python tests/browser/world_checks.py                  every check
    python tests/browser/world_checks.py rack plan        just these
    python tests/browser/world_checks.py --web DIR        another build's web folder

Needs Python's playwright and Chrome.
"""
import argparse
import http.server
import json
import sys
import tempfile
import threading
import time
from contextlib import contextmanager
from pathlib import Path
from urllib.parse import urlencode

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent.parent
sys.stdout.reconfigure(encoding="utf-8")

# Frames by hand (`frame()`), a controller to press (`pad`, `button`), keys and a mouse, and a pointer lock that `refuse` turns down.
HARNESS = """(() => {
  const real = performance.now.bind(performance), raf = window.requestAnimationFrame.bind(window), T = window.T = {refuse: false, rejected: []};
  let byHand = false, now = 0, queue = [], locked = null;
  performance.now = () => byHand ? now : real();
  window.requestAnimationFrame = f => { if (byHand) queue.push(f); else raf(t => byHand ? queue.push(f) : f(t)); return 1; };
  T.hold = () => { now = real(); byHand = true; };
  T.frame = (n = 1, ms = 16) => { while (n-- > 0) { now += ms; const q = queue; queue = []; for (const f of q) f(now); } };
  const pad = T.pad = {id: "Test pad", index: 0, connected: false, mapping: "standard", timestamp: 0, axes: [0, 0, 0, 0],
    buttons: Array.from({length: 17}, () => ({pressed: false, touched: false, value: 0}))};
  navigator.getGamepads = () => pad.connected ? [pad] : [];
  T.plug = () => { pad.connected = true; const e = new Event("gamepadconnected"); e.gamepad = pad; dispatchEvent(e); };
  T.button = (i, down) => pad.buttons[i] = {pressed: down, touched: down, value: down ? 1 : 0};
  T.key = (type, code) => { const e = new KeyboardEvent(type, {bubbles: true, cancelable: true}); Object.defineProperty(e, "keyCode", {value: code}); document.body.dispatchEvent(e); };
  T.mouse = type => document.getElementById("webgl").dispatchEvent(new MouseEvent(type, {bubbles: true, clientX: 300, clientY: 200}));
  Object.defineProperty(Document.prototype, "pointerLockElement", {get: () => locked});
  const change = () => document.dispatchEvent(new Event("pointerlockchange"));
  Element.prototype.requestPointerLock = function () {
    if (T.refuse) { setTimeout(() => document.dispatchEvent(new Event("pointerlockerror")), 0); return Promise.reject(new DOMException("The user has exited the lock before this request was completed.", "SecurityError")); }
    locked = this; change(); return Promise.resolve();
  };
  Document.prototype.exitPointerLock = () => { if (locked) { locked = null; change(); } };
  addEventListener("unhandledrejection", e => T.rejected.push(String(e.reason)));
})();"""

F, F2, F4, ENTER, W, ALT, TAB, UP, DOWN, RIGHT = 70, 113, 115, 13, 87, 18, 9, 38, 40, 39
A, BACK = 0, 8


class Launcher(http.server.BaseHTTPRequestHandler):
    """The launcher's local API, as far as the checks need it."""
    posts, pads, map, slow = [], [], b"{}", 0

    def log_message(self, *a):
        pass

    def head(self, kind="application/json"):
        self.send_response(200)
        for k, v in {"Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "*", "Access-Control-Allow-Methods": "*", "Content-Type": kind}.items():
            self.send_header(k, v)
        self.end_headers()

    def do_OPTIONS(self):
        self.head()

    def do_GET(self):
        for name, mime in [("haxen.html", "text/html"), ("haxen.js", "application/javascript")]:
            if self.path.split("?")[0] == "/" + name:
                self.head(mime + "; charset=utf-8")
                self.wfile.write((WEB / name).read_bytes())
                return
        if self.path.endswith("/pad"):
            self.head("text/event-stream")
            sent = 0
            try:
                while True:
                    while sent < len(self.pads):
                        self.wfile.write(f"data: {json.dumps(self.pads[sent])}\n\n".encode())
                        sent += 1
                    self.wfile.flush()
                    time.sleep(.01)
            except OSError:
                return
        self.head()
        self.wfile.write(self.map if "/maps/" in self.path else b"[]" if self.path.endswith("/maps") else b"null")

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
        self.posts.append((self.path, body))
        time.sleep(self.slow)
        self.head()
        self.wfile.write(b"{}")

    do_PUT = do_POST


@contextmanager
def launcher():
    Launcher.posts, Launcher.pads, Launcher.map, Launcher.slow = [], [], b"{}", 0
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Launcher)
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        yield f"http://127.0.0.1:{server.server_port}"
    finally:
        server.shutdown()


@contextmanager
def page(name="index.html", ready="window.crownDebug", script=HARNESS, hold=True, origin=None, **query):
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome", headless=True, args=["--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"])
        try:
            page = b.new_page(viewport={"width": 1280, "height": 720})
            page.errors = []
            page.on("pageerror", lambda e: page.errors.append(str(e)[:300]))
            page.add_init_script(script)
            url = origin + "/" + name if origin else (WEB / name).as_uri()
            page.goto(url + "?" + urlencode(query), timeout=60000)
            if ready:
                page.wait_for_function(ready, timeout=90000)
            if ready and hold and name == "index.html":
                page.wait_for_timeout(300)
                page.evaluate("T.hold()")
                page.wait_for_timeout(100)
                page.evaluate("T.frame(2)")
            yield page
        finally:
            b.close()


def game(**query):
    return page(renderHeight="480", **query)


def press(p, *keys):
    for key in keys:
        p.evaluate(f"T.key('keydown', {key}); T.frame(2); T.key('keyup', {key}); T.frame(2)")


def words(p):
    """The text on the screen, line by line, with its place."""
    return {w["text"]: w for w in p.evaluate("crownDebug.words()")}


# --- The game ---

def rack():
    """A stick that's held to one side when the weapons rack opens doesn't move the choice."""
    with game() as p:
        p.evaluate("crownDebug.teleport(58.5, 60.3, 180, 0); T.plug(); T.frame(2); T.pad.axes[0] = .8; T.frame()")
        p.evaluate(f"T.button({A}, true); T.frame(2, 1); T.button({A}, false); T.frame(2, 1); T.button({A}, true); T.frame(2, 1)")
        assert p.evaluate("crownDebug.range().weapon") == "M16A4", p.evaluate("crownDebug.range()")


def plan():
    """Nor when the walkthrough's floor plan opens: it starts at the room the player is in."""
    with game() as p:
        p.evaluate(f"crownDebug.teleport(53, 10, 90, 0); T.plug(); T.key('keydown', {F4}); T.frame(2); T.key('keyup', {F4}); T.pad.axes[1] = -.9; T.frame()")
        p.evaluate(f"T.button({BACK}, true); T.frame(); T.button({BACK}, false); T.frame(2)")
        assert p.evaluate("crownDebug.state().walk") == "walkthrough floor plan"
        p.evaluate(f"T.key('keydown', {ENTER}); T.frame(2); T.key('keyup', {ENTER}); T.frame()")
        assert p.evaluate("crownDebug.state().room") == "Entrance Hall", p.evaluate("crownDebug.state().room")


def tap():
    """A key pressed and let go between two frames still counts, once each time."""
    with game() as p:
        for want in ["walkthrough", "", "walkthrough"]:
            p.evaluate(f"T.key('keydown', {F4}); T.key('keyup', {F4}); T.frame()")
            assert p.evaluate("crownDebug.state().walk") == want, f"wanted '{want}'"
        p.evaluate("T.frame(3)")
        assert p.evaluate("crownDebug.state().walk") == "walkthrough"
        y = p.evaluate(f"T.key('keydown', {W}); T.key('keyup', {W}); T.frame(2); crownDebug.state().y")
        p.evaluate("T.frame(5)")
        assert p.evaluate("crownDebug.state().y") == y, "still walking after a tap"


def twice():
    """One press of A reaches the game through the browser and then through the launcher: it's still one press."""
    with launcher() as api, game(telemetry=api) as p:
        Launcher.pads.append({"c": 1, "b": 0, "a": [0, 0, 0, 0]})
        p.wait_for_timeout(300)
        p.evaluate("crownDebug.teleport(58.5, 60.3, 180, 0); T.plug(); T.frame(3)")
        assert p.evaluate("crownDebug.state().pad.bridge")
        p.evaluate(f"T.button({A}, true); T.frame()")
        assert p.evaluate("crownDebug.range().open")
        Launcher.pads.append({"c": 1, "b": 1 << A, "a": [0, 0, 0, 0]})
        p.wait_for_timeout(300)
        p.evaluate("T.frame(3)")
        assert p.evaluate("crownDebug.range().open"), "took " + str(p.evaluate("crownDebug.range().weapon"))
        # Let go and pressed again, it does choose.
        p.evaluate(f"T.button({A}, false)")
        for bits in [0, 1 << A]:
            Launcher.pads.append({"c": 1, "b": bits, "a": [0, 0, 0, 0]})
            p.wait_for_timeout(200)
            p.evaluate("T.frame(2)")
        assert p.evaluate("crownDebug.range().weapon") == "M16A4"


def door():
    """The question at the front doors takes the left stick too, and isn't answered by a press that came before it."""
    with game() as p:
        p.evaluate("""T.walk = press => {
          // Back into the hall, and out to the doors. Returns the step the question came up at, when walking stops.
          T.key('keyup', 87); crownDebug.teleport(53, 7, 270, 0); T.frame(3); crownDebug.teleport(53, 3, 270, 0); T.frame(); T.key('keydown', 87);
          for (let i = 0; i < 200; i++) {
            const y = crownDebug.state().y;
            if (i == press) T.key('keydown', 70);
            T.frame();
            if (i == press) T.key('keyup', 70);
            if (i > 2 && crownDebug.state().y == y) return i;
          }
          return -1;
        }; 0""")
        asked = p.evaluate("T.walk(-1)")
        assert asked > 0, "no question"
        for press in range(asked - 2, asked + 4):
            p.evaluate(f"T.key('keydown', {F}); T.frame(); T.key('keyup', {F}); T.frame()")
            # Frames aren't all the same length, so it's not always the very same step.
            assert p.evaluate(f"T.walk({press})") < asked + 6, "answered before it could be read"
        p.evaluate(f"T.key('keyup', {W}); T.plug(); T.frame(2); T.pad.axes[0] = .9; T.frame(2); T.pad.axes[0] = 0; T.frame(2); T.button({A}, true); T.frame(2)")
        assert "ended" in p.title(), "the stick can't choose Leave"


def refused():
    """A browser that won't capture the mouse or go fullscreen: no error, and the next click asks again."""
    with game() as p:
        p.evaluate("T.refuse = true; T.mouse('mousedown'); T.frame(); T.mouse('mouseup')")
        p.wait_for_timeout(100)
        p.evaluate("T.frame(2)")
        assert not p.evaluate("crownDebug.state().mouse"), "looks captured"
        p.evaluate("T.refuse = false; T.mouse('mousedown'); T.frame(); T.mouse('mouseup'); T.frame(2)")
        assert p.evaluate("crownDebug.state().mouse")
        p.evaluate("Element.prototype.requestFullscreen = () => Promise.reject(new TypeError('Permissions check failed')); 0")
        p.evaluate(f"T.key('keydown', {ALT}); T.key('keydown', {ENTER}); T.frame(); T.key('keyup', {ENTER}); T.key('keyup', {ALT}); T.frame()")
        p.wait_for_timeout(200)
        assert p.evaluate("T.rejected") == [], p.evaluate("T.rejected")


def lost():
    """The graphics driver takes the picture away: the page says so, and tells the launcher."""
    with launcher() as api, page(renderHeight="480", hold=False, telemetry=api) as p:
        p.wait_for_timeout(500)
        p.evaluate("document.getElementById('webgl').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()")
        p.wait_for_timeout(700)
        assert "graphics driver" in p.inner_text("body"), "a black window without a word"
        assert any("lost" in body for _, body in Launcher.posts)


def half():
    """An error while a custom map is built ends in words, not in the manor on top of half a house."""
    trouble = """(() => { const make = WebGL2RenderingContext.prototype.createTexture; let n = 0;
      WebGL2RenderingContext.prototype.createTexture = function () { if (++n == 30) throw new Error("no room for a texture"); return make.call(this); }; })();"""
    with launcher() as api:
        Launcher.map = (ROOT / "res/maps/manor.json").read_bytes()
        with page(ready=None, script=trouble, renderHeight="480", telemetry=api, map="house") as p:
            p.wait_for_selector("#loading.failed, #loading:not(*)", timeout=60000)
            p.wait_for_timeout(500)
            assert "no room for a texture" in p.inner_text("body"), p.inner_text("body")
            assert len(p.errors) == 1, f"{len(p.errors)} errors"


def sitting():
    """Every sitting starts on the first choice, also when the last one ended with "Leave table", and so does the dumbwaiter's menu. The slots offer no keys while the reels turn."""
    with game() as p:
        for name in ["Blackjack", "Roulette", "Craps", "Slots", "Texas Hold'em", "Five-card draw", "Seven-card stud", "Baccarat", "Chemin de Fer", "Three Card Poker", "Video Poker", "Liar's Dice",
                     "Chuck-a-luck", "Big Six Wheel"]:
            sit = f"crownDebug.purse(0); crownDebug.sit({json.dumps(name)}); T.frame(3)"
            p.evaluate(sit)
            press(p, RIGHT, DOWN, F)
            assert p.evaluate("crownDebug.state().seat") == "", f"{name}: still seated"
            p.evaluate(sit)
            press(p, F)
            assert p.evaluate("crownDebug.purse().marker") == 500, f"{name}: no marker the second time"
        p.evaluate("crownDebug.purse(50); crownDebug.sit('Slots'); T.frame(3)")
        assert "Choose" in words(p)
        press(p, F)
        p.evaluate("T.frame(20)")
        assert "Reels spinning..." in words(p) and "Choose" not in words(p), list(words(p))
        p.evaluate("T.frame(400)")
        assert "Reels spinning..." not in words(p) and "Choose" in words(p), list(words(p))
        p.evaluate("crownDebug.teleport(23, 46, 0, 0, .1); T.frame(2)")
        press(p, 27, F, UP, F)
        assert "Dumbwaiter - choose a floor" in words(p), list(words(p))
        press(p, F, F)
        p.evaluate("T.frame(120)")
        assert p.evaluate("crownDebug.state().z") > .2, "the dumbwaiter's menu starts on \"Stay here\" the second time"


def prompts():
    """A rope says why it's there, and the sprite preview's buttons stand clear of the prompt."""
    house = json.loads((ROOT / "res/maps/manor.json").read_text(encoding="utf-8"))
    house["fixtures"].append({"type": "velvetRope", "x": 53, "y": 12})
    with launcher() as api:
        Launcher.map = json.dumps(house).encode()
        with game(telemetry=api, map="house") as p:
            p.evaluate("T.frame(120, 100); crownDebug.teleport(53, 13.2, -90, 0); T.frame(2)")
            assert "Roped off - this way is closed." in words(p), list(words(p))
            p.evaluate("crownDebug.teleport(7, 22.4, 90, 0); T.frame(2)")
            assert "Roped off - playing with friends isn't open yet." in words(p), list(words(p))
            p.evaluate("crownDebug.teleport(90.5, 10.3, -90, 0); T.frame(2)")
            press(p, F2)
            seen = words(p)
            assert "R: Rotate" in seen, list(seen)
            for button in ["C: Next", "R: Rotate", "F2: Close", "H: Guests", "J: Dress", "K: Pose"]:
                assert seen[button]["y"] + seen[button]["h"] <= seen["Play garden chess"]["y"], f"{button} is under the prompt"


def rooms():
    """A floor with more rooms than the plan's list has lines for: it scrolls to the one that's chosen, clear of the words under it."""
    with launcher() as api:
        Launcher.map = (ROOT / "tests/maps/first-manor-0.26.005.json").read_bytes()
        with game(telemetry=api, map="house") as p:
            press(p, F4, TAB)
            for first in ["1  Entrance Hall", "24  Corridor"]:
                seen = words(p)
                rows = [w for t, w in seen.items() if "  " in t and t.split("  ")[0].isdigit()]
                below = next(w for t, w in seen.items() if "from the front desk" in t or "No way in" in t)
                assert first in seen and len(rows) > 15, list(seen)
                assert max(w["y"] + w["h"] for w in rows) <= below["y"] + 2, "the list runs into the words below it"
                press(p, UP)


# --- Haxen ---

def editor(origin=None, **query):
    return page("haxen.html", "document.querySelector('#rooms .room')", "", origin=origin, **query)


def stroke():
    """A second mouse button in the middle of a stroke doesn't lose its undo step."""
    with editor() as p:
        p.keyboard.press("Escape")
        p.keyboard.press("b")
        p.locator("#rooms .room").first.click()
        at = p.locator("#canvas").bounding_box()
        x, y = at["x"] + at["width"] / 2, at["y"] + at["height"] / 2
        p.mouse.move(x, y)
        p.mouse.down()
        p.mouse.move(x + 90, y, steps=6)
        p.mouse.down(button="right")
        p.mouse.move(x + 90, y + 40, steps=3)
        p.mouse.up(button="right")
        p.mouse.up()
        assert p.title().startswith("* "), "painted, but not marked as changed"
        assert p.locator("#undo").is_enabled(), "nothing to undo"


def again():
    """A map file that wasn't imported after all can be picked once more."""
    with editor() as p, tempfile.TemporaryDirectory() as folder:
        p.evaluate("asked = 0; confirm = () => { asked++; return false; }; 0")
        file = Path(folder) / "house.json"
        file.write_bytes((ROOT / "res/maps/manor.json").read_bytes())
        p.keyboard.press("Escape")
        p.locator("#addroom").click()
        for n in (1, 2):
            # What Chrome does with a picked file: no news if the box holds it already.
            if p.evaluate("document.getElementById('file').value") == "":
                p.set_input_files("#file", str(file))
            p.wait_for_timeout(300)
            assert p.evaluate("asked") == n, "the second pick does nothing"


def invalid_import():
    """A broken grid must leave the open document and its undo history intact."""
    with editor() as p:
        p.keyboard.press("Escape")
        p.locator("#addroom").click()
        title = p.title()
        p.on("dialog", lambda dialog: dialog.accept())
        p.set_input_files("#file", {"name": "bad.json", "mimeType": "application/json",
                                    "buffer": b'{"format":"crown-and-card-map","version":3,"rows":["##","#"]}'})
        p.locator("#message.bad").wait_for(timeout=5000)
        assert p.title() == title and p.locator("#undo").is_enabled()


def saving():
    """What changes while the launcher is still saving isn't taken for saved."""
    with launcher() as origin, editor(origin, api=origin + "/api") as p:
        p.keyboard.press("Escape")
        Launcher.slow = 1
        p.keyboard.press("Control+s")
        p.wait_for_timeout(400)
        p.locator("#addroom").click()
        p.wait_for_timeout(1500)
        assert p.title().startswith("* "), "called saved without the new room"
        p.keyboard.press("Control+s")
        p.wait_for_timeout(1500)
        assert not p.title().startswith("* ")


def standalone():
    """An API parameter cannot redirect a standalone editor's saves."""
    with launcher() as origin, editor(api=origin + "/api") as p:
        p.keyboard.press("Escape")
        p.keyboard.press("Control+s")
        p.wait_for_function("document.querySelector('#message').textContent.includes('in this browser')", timeout=5000)


def dialog():
    """Keys pressed while the list of maps is open don't change the map behind it."""
    with editor() as p:
        p.keyboard.press("Escape")
        p.locator("#addroom").click()
        assert p.locator("#undo").is_enabled()
        p.keyboard.press("Control+o")
        p.keyboard.press("Control+z")
        assert p.locator("#undo").is_enabled(), "undone behind the list"
        p.keyboard.press("Escape")
        p.keyboard.press("Control+z")
        assert not p.locator("#undo").is_enabled(), "the keys stay off after the list is closed"


CHECKS = [rack, plan, tap, twice, door, refused, lost, half, sitting, prompts, rooms, stroke, again, invalid_import, saving, standalone, dialog]

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--web", type=Path, default=ROOT / "web")
    a = ap.parse_args()
    WEB = a.web.resolve()
    bad = 0
    for check in CHECKS:
        if a.names and check.__name__ not in a.names:
            continue
        began = time.time()
        try:
            check()
            print(f"ok   {check.__name__} ({time.time() - began:.0f}s)")
        except Exception as e:
            bad += 1
            print(f"FAIL {check.__name__}: {check.__doc__} -- {type(e).__name__}: {str(e)[:400]}")
    print("BROWSER CHECKS", "OK" if not bad else f"{bad} failed")
    raise SystemExit(1 if bad else 0)
