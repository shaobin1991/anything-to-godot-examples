"""Exercise all exported games under a project subpath on plain static HTTP."""
import argparse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import threading
from urllib.parse import unquote, urlsplit
from playwright.sync_api import sync_playwright
from runtime_cache_check import verify_runtime_cache, verify_previous_runtime

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "/anything-to-godot-examples/"
SITE = ROOT / "_site"


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def translate_path(self, path):
        path = unquote(urlsplit(path).path)
        if not path.startswith(PREFIX):
            return str(SITE / "__not_found__")
        candidate = (SITE / path[len(PREFIX):]).resolve()
        return str(candidate if candidate.is_relative_to(SITE.resolve()) else SITE / "__not_found__")


def exercise(page, key):
    state = lambda: page.evaluate("window.__port_state")
    wait = lambda expression, timeout=15000: page.wait_for_function(expression, timeout=timeout)
    hold = lambda key, ms: (page.keyboard.down(key), page.wait_for_timeout(ms), page.keyboard.up(key))
    if key == "cocos-2048":
        page.mouse.click(320, 568)
        wait("window.__port_state.playing && !window.__port_state.transitioning")
        before = state()["cells"]
        for direction in ["ArrowLeft", "ArrowUp", "ArrowRight", "ArrowDown"] * 3:
            page.keyboard.press(direction)
            page.wait_for_timeout(80)
        assert state()["cells"] != before and state()["score"] > 0
        return ["mode button starts game", "arrow inputs change board and merge score"]
    if key == "cocos-blockgame":
        before = state()["position"][0]
        page.keyboard.press("ArrowLeft")
        wait(f"window.__port_state.position[0]<{before}")
        page.keyboard.press("ArrowUp")
        hold("ArrowDown", 200)
        wait("!window.__port_state.fast")
        return ["move left", "rotation input", "fast drop and release"]
    if key == "creator-flappy":
        page.mouse.click(150, 220)
        wait("window.__port_state.mode===1")
        before = state()["bird_y"]
        page.mouse.click(150, 220)
        page.wait_for_timeout(150)
        assert state()["bird_y"] > before
        wait("window.__port_state.mode===3")
        page.wait_for_timeout(500)
        page.mouse.click(86, 260)
        wait("window.__port_state.mode===1")
        return ["start", "flap moves upward", "collision ends round", "replay"]
    if key == "creator-star-catcher":
        page.mouse.click(480, 370)
        wait("window.__port_state.running")
        before = state()["player"][0]
        hold("d", 250)
        assert state()["player"][0] > before
        return ["start button", "D moves player"]
    if key == "creator-airplane":
        page.mouse.click(360, 1050)
        wait("window.__port_state.started")
        page.mouse.move(360, 950)
        page.mouse.down()
        page.mouse.move(420, 900, steps=5)
        wait("window.__port_state.fired>1 && window.__port_state.player[0]>0")
        page.mouse.up()
        wait("!window.__port_state.shooting")
        return ["first press starts", "held pointer fires", "drag moves", "release stops firing"]
    if key == "unity-tictactoe":
        page.mouse.click(367, 240)
        wait("window.__port_state.cells.some(x=>x===1)")
        wait("window.__port_state.turn_x || window.__port_state.status!=='InGame'")
        assert state()["cells"].count(2) == 1
        page.mouse.click(860, 480)
        wait("window.__port_state.cells.every(x=>x===0)")
        return ["human cell selection", "AI reply", "reset"]
    if key == "unity-pong":
        page.mouse.click(640, 339)
        wait("window.__port_state.mode==='Modes'")
        page.mouse.click(640, 284)
        wait("window.__port_state.mode==='HumanVsAI'")
        before = state()["rackets"][1][1]
        hold("ArrowUp", 150)
        assert state()["rackets"][1][1] < before
        page.keyboard.press("Escape")
        wait("window.__port_state.mode==='Menu'")
        return ["mode selection", "paddle input", "return to menu"]
    if key == "unreal-tetris":
        before = state()["position"][0]
        page.keyboard.press("a")
        wait(f"window.__port_state.position[0]<{before}")
        for _ in range(20):
            page.keyboard.press("s")
            page.keyboard.press("s")
            page.wait_for_timeout(25)
            before = state()["rotation"]
            page.keyboard.press("q")
            page.wait_for_timeout(50)
            if state()["rotation"] != before:
                break
        else:
            raise AssertionError("No source Q rotation observed")
        return ["A moves", "S drops", "source Q rotation"]
    if key == "unreal-pong":
        before = state()
        hold("w", 250)
        assert state()["player"] > before["player"] and state()["ball"] != before["ball"]
        return ["source reversed W movement", "ball simulation"]
    if key == "laya-hitmole":
        page.mouse.click(400, 470)
        wait("window.__port_state.phase==='game'")
        wait("window.__port_state.moles.some(m=>m.shown&&!m.hit)")
        mole = next(m for m in state()["moles"] if m["shown"] and not m["hit"])
        page.mouse.click(mole["x"] + 55, mole["y"] + 45)
        wait("window.__port_state.moles.some(m=>m.hit)")
        wait("window.__port_state.phase==='over'")
        page.mouse.click(400, 425)
        wait("window.__port_state.phase==='start'")
        return ["start", "mole hit", "timed result", "return to menu"]
    if key == "laya-snake":
        before = state()["target"][0]
        hold("ArrowLeft", 250)
        assert state()["target"][0] < before
        page.keyboard.press("r")
        wait("window.__port_state.segments.length===5 && window.__port_state.target[0]===320")
        return ["keyboard movement", "reset sample"]
    if key == "egret-snake":
        page.keyboard.down("ArrowLeft")
        wait("window.__port_state.dead", 20000)
        page.keyboard.up("ArrowLeft")
        page.wait_for_timeout(700)
        page.keyboard.press("Space")
        wait("!window.__port_state.dead")
        assert len(state()["body"]) == 6
        return ["held direction accelerates", "wall death", "space restarts"]
    if key == "egret-finger-guess":
        page.mouse.click(320, 800)
        wait("window.__port_state.screen==='game' && window.__port_state.accepting")
        current = state()
        left, right = current["left"], current["right"]
        choice = 1 if left == right else 0 if (left, right) in [(0, 2), (1, 0), (2, 1)] else 2
        page.mouse.click([106, 320, 534][choice], 1060)
        wait("window.__port_state.score===1")
        return ["start", "source hand comparison", "correct choice scores"]
    raise ValueError(key)


def main(args):
    cases = json.loads((ROOT / "cases.json").read_text(encoding="utf-8"))
    output = ROOT / ".build"
    (output / "screenshots").mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{server.server_port}{PREFIX}"
    report = {"passed": False, "hosting": "plain HTTP, project subpath, no isolation headers", "cases": []}
    try:
        with sync_playwright() as p:
            launch = {"headless": True, "args": ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"]}
            if args.channel:
                launch["channel"] = args.channel
            browser = p.chromium.launch(**launch)
            if len(cases) >= 2:
                shared = json.loads((output / "runtime-sharing.json").read_text(encoding="utf-8"))["cases"]
                matching = [row["id"] for row in shared if row["runtime"] == shared[0]["runtime"]]
                report["runtime_cache"] = verify_runtime_cache(browser, base, matching[0], matching[-1])
                print("Runtime cache PASS", flush=True)
            runtime_manifest = json.loads((output / "runtime-sharing.json").read_text(encoding="utf-8"))
            report["previous_runtime"] = []
            for previous in runtime_manifest.get("retained_runtimes", []):
                key = cases[0]["id"]
                shell = (SITE / key / "index.html").read_text(encoding="utf-8")
                report["previous_runtime"].append(verify_previous_runtime(browser, base, key, shell, previous))
                print("Previous page runtime PASS", flush=True)
            home = browser.new_page(viewport={"width": 1280, "height": 900})
            home.goto(base)
            assert home.locator("article").count() == len(cases)
            home.screenshot(path=str(output / "screenshots/gallery.png"), full_page=True)
            for case in cases:
                key = case["id"]
                if args.cases and key not in args.cases:
                    continue
                record = {"id": key, "passed": False, "errors": []}
                text = (ROOT / "games" / key / "project.godot").read_text(encoding="utf-8")
                width = int(re.search(r"viewport_width\s*=\s*(\d+)", text)[1])
                height = int(re.search(r"viewport_height\s*=\s*(\d+)", text)[1])
                page = browser.new_page(viewport={"width": width, "height": height})
                page.on("pageerror", lambda e, r=record: r["errors"].append(str(e)))
                page.on("console", lambda e, r=record: r["errors"].append(e.text) if e.type == "error" else None)
                page.on("response", lambda e, r=record: r["errors"].append(f"HTTP {e.status} {e.url}") if e.status >= 400 else None)
                try:
                    response = page.goto(base + key + "/")
                    assert response.status == 200
                    assert response.headers.get("cross-origin-embedder-policy") is None
                    page.wait_for_function("window.__port_state", timeout=90000)
                    page.wait_for_timeout(250)
                    record["checks"] = exercise(page, key)
                    record["state"] = page.evaluate("window.__port_state")
                    page.locator("#canvas").screenshot(path=str(output / "screenshots" / f"{key}.png"))
                    record["passed"] = not record["errors"]
                except Exception as error:
                    record["failure"] = repr(error)
                finally:
                    page.close()
                credits = home.goto(base + f"credits/{key}.html")
                assert credits.status == 200
                assert home.locator("a[href*='SOURCE_LICENSE']").count() == 1
                report["cases"].append(record)
                print(key, "PASS" if record["passed"] else record, flush=True)
            browser.close()
        report["passed"] = all(case["passed"] for case in report["cases"]) and bool(report["cases"])
    finally:
        server.shutdown()
        server.server_close()
        report_name = "browser-selected.json" if args.cases else "browser.json"
        (output / report_name).write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", help="Installed browser channel, such as msedge; defaults to Playwright Chromium")
    parser.add_argument("--cases", nargs="*")
    raise SystemExit(main(parser.parse_args()))
