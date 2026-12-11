"""Browser checks for cross-game engine reuse and storage failure fallback."""
from urllib.parse import urlsplit
import json
from share_runtime import CONFIG, CACHE_BLOCK


def verify_previous_runtime(browser, base, key, shell, previous_runtime):
    shell = CACHE_BLOCK.sub("", shell)
    match = CONFIG.search(shell)
    config = json.loads(match[1])
    old_base = config["executable"]
    config["executable"] = "../" + previous_runtime
    config["fileSizes"] = {}
    shell = shell[:match.start(1)] + json.dumps(config) + shell[match.end(1):]
    shell = shell.replace(f'<script src="{old_base}.js">', f'<script src="{config["executable"]}.js">')
    context = browser.new_context()
    errors = []
    requested = []
    try:
        page = context.new_page()
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on("response", lambda response: errors.append(str(response.status)) if response.status >= 400 else None)
        page.on("request", lambda request: requested.append(request.url) if request.url.endswith(".wasm") else None)
        context.route(base + key + "/", lambda route: route.fulfill(status=200, content_type="text/html", body=shell))
        page.goto(base + key + "/")
        page.wait_for_function("window.__port_state", timeout=90000)
        assert not errors, errors
        assert requested == [base + previous_runtime + ".wasm"], requested
        return {"previous_page_engine_loads": True, "runtime": previous_runtime}
    finally:
        context.close()


def verify_runtime_cache(browser, base, first, second):
    context = browser.new_context()
    try:
        page = context.new_page()
        page.goto(base)
        name = "atg-runtime-v1:" + urlsplit(base).path
        stale = base + "runtime/retired/engine.wasm"
        other_name = name + "unrelated-gallery/"
        page.evaluate("""async ({name, stale, other}) => {
            await (await caches.open(name)).put(stale, new Response('old engine'));
            await (await caches.open(other)).put(stale, new Response('unrelated'));
        }""", {"name": name, "stale": stale, "other": other_name})
        page.goto(base + first + "/")
        page.wait_for_function("window.__port_state", timeout=90000)
        page.evaluate("window.__runtime_cache.writes")
        assert page.evaluate("window.__runtime_cache.status") == "network"
        assert not page.evaluate("async ({name, stale}) => !!await (await caches.open(name)).match(stale)",
                                 {"name": name, "stale": stale})
        assert page.evaluate("async ({name, stale}) => !!await (await caches.open(name)).match(stale)",
                             {"name": other_name, "stale": stale})
        # HTTP cache cannot hide a failure: block all engine requests at the network layer.
        attempted = []
        def block(route):
            attempted.append(route.request.url)
            route.abort()
        context.route("**/*.wasm", block)
        page.close()
        page = context.new_page()
        page.goto(base + second + "/")
        page.wait_for_function("window.__port_state", timeout=90000)
        assert page.evaluate("window.__runtime_cache.status") == "hit"
        page.reload()
        page.wait_for_function("window.__port_state", timeout=90000)
        assert page.evaluate("window.__runtime_cache.status") == "hit"
        assert not attempted, attempted
    finally:
        context.close()
    fallbacks = {}
    for label, setup in {
        "storage_denied": "Object.defineProperty(window, 'caches', {get() {throw new Error('denied')}})",
        "quota_exceeded": "Cache.prototype.put = () => Promise.reject(new DOMException('full', 'QuotaExceededError'))",
    }.items():
        context = browser.new_context()
        try:
            context.add_init_script(setup)
            page = context.new_page()
            page.goto(base + first + "/")
            page.wait_for_function("window.__port_state", timeout=90000)
            page.evaluate("window.__runtime_cache.writes")
            assert page.evaluate("window.__runtime_cache.status") == "network"
            fallbacks[label] = True
        finally:
            context.close()
    return {"cross_game_hit_without_network": True, "repeat_hit_without_network": True,
            "stale_entry_removed": True, "unrelated_cache_preserved": True, **fallbacks}
