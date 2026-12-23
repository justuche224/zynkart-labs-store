import downloads from "./fdroid/downloads.json";

const REPO = "/fdroid/repo/";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const file = url.pathname.startsWith(REPO) ? url.pathname.slice(REPO.length) : "";
    if (Object.hasOwn(downloads, file)) return passThrough(request, downloads[file]);

    // Serve F-Droid repo files without Cloudflare's redirect from "=" to "%3D" in asset paths.
    // fdroidserver names icons like icon_<base64>=.png, and F-Droid clients don't follow that redirect.
    url.pathname = url.pathname.replaceAll("=", "%3D");
    return env.ASSETS.fetch(new Request(url, request));
  },
};

// Cloudflare won't host a file over 25 MiB, so bigger APKs are streamed from the app's GitHub release.
// F-Droid checks what it receives against the SHA-256 in our signed index.
async function passThrough(request, source) {
  if (request.method !== "GET" && request.method !== "HEAD") return new Response(null, { status: 405 });
  const ask = new Headers({ "User-Agent": "zynkart-labs" });
  for (const h of ["Range", "If-Range"]) if (request.headers.has(h)) ask.set(h, request.headers.get(h)); // resumed downloads

  const from = await fetch(source, { method: request.method, headers: ask });
  if (!from.ok && from.status !== 416) return new Response("Download unavailable", { status: 502 });

  const headers = new Headers({ "Content-Type": "application/vnd.android.package-archive" });
  for (const h of ["Content-Length", "Content-Range", "Accept-Ranges", "ETag", "Last-Modified"])
    if (from.headers.has(h)) headers.set(h, from.headers.get(h));
  return new Response(from.body, { status: from.status, headers });
}
