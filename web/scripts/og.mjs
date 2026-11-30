/**
 * Renders scripts/og.html to public/og.png at 1200x630.
 *
 * Uses headless Chrome over the DevTools protocol, so it needs no npm
 * dependency. Run it with `npm run og` after editing og.html.
 */
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const source = pathToFileURL(join(here, "og.html")).href;
const target = resolve(here, "..", "public", "og.png");

const CHROME_PATHS = [
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  "/Applications/Chromium.app/Contents/MacOS/Chromium",
  "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser",
  "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
];

const { existsSync } = await import("node:fs");
const chrome = CHROME_PATHS.find((p) => existsSync(p));
if (!chrome) {
  console.error(
    "No Chrome-family browser found. Install one, or add its path to CHROME_PATHS.",
  );
  process.exit(1);
}

const PORT = 9333;
const profile = mkdtempSync(join(tmpdir(), "sts-og-"));
const proc = spawn(
  chrome,
  [
    "--headless=new",
    "--disable-gpu",
    "--no-first-run",
    `--remote-debugging-port=${PORT}`,
    `--user-data-dir=${profile}`,
  ],
  { stdio: "ignore" },
);

const cleanup = async () => {
  proc.kill();
  // Chrome keeps writing to its profile for a moment after SIGTERM.
  await new Promise((r) => setTimeout(r, 400));
  try {
    rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
  } catch {
    // A leftover temp profile is harmless.
  }
};

try {
  // Wait for the DevTools endpoint.
  let ready = false;
  for (let i = 0; i < 60; i++) {
    try {
      await fetch(`http://127.0.0.1:${PORT}/json/version`);
      ready = true;
      break;
    } catch {
      await new Promise((r) => setTimeout(r, 250));
    }
  }
  if (!ready) throw new Error("Chrome did not start in time.");

  const target_ = await (
    await fetch(`http://127.0.0.1:${PORT}/json/new?about:blank`, {
      method: "PUT",
    })
  ).json();

  const ws = new WebSocket(target_.webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));

  let id = 0;
  const pending = new Map();
  const seen = [];
  ws.onmessage = (e) => {
    const msg = JSON.parse(e.data);
    if (msg.id && pending.has(msg.id)) {
      pending.get(msg.id)(msg.result);
      pending.delete(msg.id);
    } else if (msg.method) seen.push(msg.method);
  };
  const send = (method, params = {}) =>
    new Promise((r) => {
      const n = ++id;
      pending.set(n, r);
      ws.send(JSON.stringify({ id: n, method, params }));
    });

  await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", {
    width: 1200,
    height: 630,
    deviceScaleFactor: 1,
    mobile: false,
  });
  await send("Page.navigate", { url: source });

  for (let i = 0; i < 100; i++) {
    if (seen.includes("Page.loadEventFired")) break;
    await new Promise((r) => setTimeout(r, 100));
  }
  // Give the web fonts and the background painting a moment to settle.
  await new Promise((r) => setTimeout(r, 1500));

  const shot = await send("Page.captureScreenshot", { format: "png" });
  const raw = Buffer.from(shot.data, "base64");
  ws.close();

  // Squeeze the file down if sharp is around (Astro installs it for its
  // image service). Purely optional: without it the screenshot ships as is.
  let out = raw;
  try {
    const sharp = (await import("sharp")).default;
    out = await sharp(raw).png({ palette: true, quality: 92, effort: 8 }).toBuffer();
  } catch {
    // No sharp, no compression. Not worth failing over.
  }

  writeFileSync(target, out);
  console.log(`Wrote ${target} (1200x630, ${Math.round(out.length / 1024)} kB)`);
} finally {
  await cleanup();
}

process.exit(0);
