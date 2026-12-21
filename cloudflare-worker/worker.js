// Cloudflare Worker: the STABLE public endpoint for the Qwen model.
//
// Public URL: https://<zone>/qwen/v1/chat/completions  (Authorization: Bearer <key>)
//
// The Worker proxies only /qwen/v1/models, /qwen/v1/chat/completions and
// /qwen/api/tags to the Cloudflare named tunnel "qwen-ollama", whose ingress
// points at the relay inside the Codespace (http://127.0.0.1:8787).
// Nothing is stored, so the URL never changes when the Codespace restarts.
//
// Bindings (wrangler.toml):
//   [vars] QWEN_API_KEY, QWEN_PREFIX (default /qwen)
//   [[kv_namespaces]] binding = "QWEN_KV"   (optional: KV key "tunnel_url" lets
//        you switch the backend without redeploying; otherwise use TUNNEL_URL)

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
  });
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (req.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Headers": "authorization, content-type",
          "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        },
      });
    }
    const key = env.QWEN_API_KEY || "";
    const auth = req.headers.get("Authorization") || "";
    if (!key || auth !== `Bearer ${key}`) return json({ error: { message: "unauthorized" } }, 401);

    const prefix = env.QWEN_PREFIX || "/qwen";
    let path = url.pathname;
    if (!path.startsWith(prefix)) return json({ error: { message: "not found" } }, 404);
    path = path.slice(prefix.length) || "/";
    if (path === "/health") return json({ ok: true });
    if (!["/v1/models", "/v1/chat/completions", "/api/tags"].includes(path)) {
      return json({ error: { message: "not found" } }, 404);
    }
    let tunnel = env.TUNNEL_URL || "";
    if (!tunnel && env.QWEN_KV) tunnel = await env.QWEN_KV.get("tunnel_url") || "";
    if (!tunnel) return json({ error: { message: "TUNNEL_URL is not set" } }, 503);

    const upstream = tunnel.replace(/\/$/, "") + path;
    const init = { method: req.method, headers: {} };
    if (req.method === "POST") {
      init.body = req.body;
      init.headers["Content-Type"] = req.headers.get("Content-Type") || "application/json";
      init.duplex = "half";
    }
    const res = await fetch(upstream, init);
    const headers = new Headers(res.headers);
    headers.set("Access-Control-Allow-Origin", "*");
    headers.delete("content-length");
    return new Response(res.body, { status: res.status, headers });
  },
};
