# SPDX-License-Identifier: AGPL-3.0-or-later
"""
Uses Haxen, the map editor, in headless Chrome and checks what the unit tests can't reach: its mouse, keys and saving. Build it
first (haxe haxen.hxml). The game has its own checks: tests/game/game_checks.py.

    python tests/browser/haxen_checks.py                  every check
    python tests/browser/haxen_checks.py stroke dialog    just these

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


class Launcher(http.server.BaseHTTPRequestHandler):
    """The launcher's local API, as far as the checks need it: no maps yet, and it takes `slow` seconds to save one."""
    slow = 0

    def log_message(self, *a):
        pass

    def answer(self, body=b"{}"):
        self.send_response(200)
        for name, value in {"Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "*", "Access-Control-Allow-Methods": "*",
                            "Content-Type": "application/json", "Content-Length": len(body)}.items():
            self.send_header(name, str(value))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self.answer()

    def do_GET(self):
        for name, mime in [("haxen.html", "text/html"), ("haxen.js", "application/javascript")]:
            if self.path.split("?")[0] == "/" + name:
                data = (ROOT / "web" / name).read_bytes()
                self.send_response(200)
                self.send_header("Content-Type", mime + "; charset=utf-8")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
        self.answer(b"[]" if self.path.endswith("/maps") else b"null")

    def do_PUT(self):
        self.rfile.read(int(self.headers.get("Content-Length", 0)))
        time.sleep(self.slow)
        self.answer()

    do_POST = do_PUT


@contextmanager
def launcher():
    Launcher.slow = 0
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Launcher)
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        yield f"http://127.0.0.1:{server.server_port}"
    finally:
        server.shutdown()


@contextmanager
def editor(origin=None, **query):
    """Haxen with the manor open, as from a folder, or from the launcher when its address is given as `api`."""
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome", headless=True)
        try:
            page = b.new_page(viewport={"width": 1280, "height": 720})
            url = origin + "/haxen.html" if origin else (ROOT / "web/haxen.html").as_uri()
            page.goto(url + "?" + urlencode(query), timeout=60000)
            page.wait_for_function("document.querySelector('#rooms .room')", timeout=60000)
            yield page
        finally:
            b.close()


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


def drive():
    """A front drive goes to the front doors, wherever it's clicked."""
    house = json.loads((ROOT / "res/maps/manor.json").read_text(encoding="utf-8"))
    doors = next(f for f in house["fixtures"] if f["type"] == "frontDoors")
    house["fixtures"] = [f for f in house["fixtures"] if f["type"] != "frontDrive"]
    with editor() as p:
        p.on("dialog", lambda dialog: dialog.accept())
        p.keyboard.press("Escape")
        p.set_input_files("#file", {"name": "house.json", "mimeType": "application/json", "buffer": json.dumps(house).encode()})
        p.wait_for_timeout(500)
        p.keyboard.press("x")
        p.locator("#selection select").first.select_option("frontDrive")
        at = p.locator("#canvas").bounding_box()
        p.mouse.click(at["x"] + at["width"] / 2 + 37, at["y"] + at["height"] / 2)
        p.wait_for_timeout(500)
        assert p.locator("#undo").is_enabled(), "nothing placed"
        where = [float(v) for v in p.eval_on_selector_all("#selection input[type=number]", "all => all.slice(0, 2).map(i => i.value)")]
        assert where == [doors["x"], doors["y"]], f"it stands at {where}"
        told = p.locator("#problems").inner_text()
        assert "drive" not in told, told


CHECKS = [stroke, again, invalid_import, saving, standalone, dialog, drive]

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    names = ap.parse_args().names
    bad = 0
    for check in CHECKS:
        if names and check.__name__ not in names:
            continue
        try:
            check()
            print(f"ok   {check.__name__}")
        except Exception as e:
            bad += 1
            print(f"FAIL {check.__name__}: {check.__doc__} -- {type(e).__name__}: {str(e)[:400]}")
    print("HAXEN CHECKS", "OK" if not bad else f"{bad} failed")
    raise SystemExit(1 if bad else 0)
