"""Measure game readiness and browser resource transfers on a deployed gallery."""
import argparse
import json
from pathlib import Path
import time
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


def measure(args):
    cases = json.loads((ROOT / "cases.json").read_text(encoding="utf-8"))
    known = {case["id"] for case in cases}
    if set(args.cases) - known:
        raise ValueError("Unknown case ID")
    if urlsplit(args.url).scheme not in {"http", "https"}:
        raise ValueError("Use an HTTP or HTTPS gallery URL")
    report = {"url": args.url, "visits": [], "errors": []}
    with sync_playwright() as p:
        launch = {"headless": True, "args": ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"]}
        if args.channel:
            launch["channel"] = args.channel
        browser = p.chromium.launch(**launch)
        context = browser.new_context()
        page = context.new_page()
        page.on("pageerror", lambda error: report["errors"].append(str(error)))
        for key in args.cases:
            for visit in ("first", "repeat"):
                start = time.monotonic()
                response = page.goto(args.url.rstrip("/") + "/" + key + "/",
                                     wait_until="domcontentloaded", timeout=180000)
                if not response or response.status != 200:
                    raise RuntimeError(f"Failed to load {key}")
                page.wait_for_function("window.__port_state", timeout=180000)
                row = {"id": key, "visit": visit, "ready_seconds": round(time.monotonic() - start, 3)}
                row["runtime_cache"] = page.evaluate("window.__runtime_cache?.status || 'unavailable'")
                page.evaluate("window.__runtime_cache?.writes")
                row["resources"] = page.evaluate(r"""() => performance.getEntriesByType('resource')
                    .filter(r => /\.(wasm|pck|js)$/.test(new URL(r.name).pathname))
                    .map(r => ({url:r.name, transfer_bytes:r.transferSize,
                        encoded_bytes:r.encodedBodySize, decoded_bytes:r.decodedBodySize,
                        duration_ms:r.duration}))""")
                report["visits"].append(row)
                print(json.dumps(row), flush=True)
        browser.close()
    report["passed"] = not report["errors"]
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", required=True, help="Gallery root URL, including repository subpath")
    parser.add_argument("--channel", help="Installed browser channel, such as msedge")
    parser.add_argument("--cases", nargs="+", default=["cocos-blockgame"])
    args = parser.parse_args()
    output = ROOT / ".build/loading.json"
    output.parent.mkdir(exist_ok=True)
    try:
        result = measure(args)
    except Exception as error:
        result = {"url": args.url, "passed": False, "failure": repr(error)}
    output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    raise SystemExit(0 if result["passed"] else 1)
