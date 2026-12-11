// Cache only content-addressed engine binaries, never mutable game resources.
(function (relativeURL, activeURLs) {
    const target = new URL(relativeURL, location.href).href;
    const active = new Set(activeURLs.map(url => new URL(url, location.href).href));
    const name = "atg-runtime-v1:" + new URL("../", location.href).pathname;
    const nativeFetch = window.fetch.bind(window);
    const state = window.__runtime_cache = {status: "unused", writes: Promise.resolve()};
    window.fetch = async function (input, options) {
        const request = new Request(input, options);
        if (request.url !== target || request.method !== "GET" || request.headers.has("range")) {
            return nativeFetch(input, options);
        }
        let cache;
        try {
            cache = await caches.open(name);
            const stored = await cache.match(request);
            if (stored) {
                state.status = "hit";
                return stored;
            }
        } catch (_) {
            // Storage may be denied, full or unavailable on this origin.
        }
        state.status = "network";
        const response = await nativeFetch(input, options);
        if (cache && response.status === 200 &&
                (response.headers.get("content-type") || "").split(";")[0].trim() === "application/wasm") {
            const copy = response.clone();
            state.writes = (async () => {
                for (const key of await cache.keys()) {
                    if (!active.has(key.url)) await cache.delete(key);
                }
                await cache.put(request, copy);
            })().catch(() => {});
        }
        return response;
    };
})(__RUNTIME_WASM__, __ACTIVE_WASM__);
