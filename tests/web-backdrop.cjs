// Run against the unpacked release extension with Playwright's Chromium.
const assert = require("node:assert/strict");
const path = require("node:path");
const { chromium } = require("playwright-core");

const surface = `<!doctype html><meta charset="utf-8"><title>Conversation fixture</title>
<style>
* { box-sizing: border-box }
body { margin: 0; color: #271f22 }
main { height: 100vh; display: flex; flex-direction: column; background-color: white }
.turns { flex: 1; overflow-y: auto; background-color: white }
article { padding: 18px; min-height: 120px }
form,pre { background-color: rgb(111, 121, 131) }
@media (prefers-color-scheme: dark) {
  body { color: #ece8e7 }
  main,.turns { background-color: #222 }
}
</style>
<main><div class="turns" role="log">${Array.from({ length: 10 }, (_, n) =>
  `<article data-testid="conversation-turn-${n}"><p data-message-author-role="assistant">Sample ${n}</p><pre>code</pre></article>`
).join("")}</div><form><textarea aria-label="Message"></textarea></form></main>`;
const extension = path.resolve(process.argv[2] || ".build/web-backdrop");
const imageName = /chat-backdrop\.jpg/;
const painted = page => page.locator("main").evaluate(el => getComputedStyle(el).backgroundImage);
async function waitForPaint(page, enabled) {
  await page.waitForFunction(expected =>
    getComputedStyle(document.querySelector("main")).backgroundImage.includes("chat-backdrop.jpg") === expected,
    enabled, { timeout: 5000 });
}

async function run() {
  const context = await chromium.launchPersistentContext("", {
    channel: "chromium",
    executablePath: process.argv[3] || chromium.executablePath(),
    headless: true,
    ignoreDefaultArgs: ["--disable-extensions"],
    args: ["--enable-unsafe-extension-debugging"],
    viewport: { width: 1100, height: 760 }
  });
  try {
    await context.route(/^https?:\/\//, route => {
      if (route.request().resourceType() !== "document") return route.abort();
      const url = new URL(route.request().url());
      const landing = url.searchParams.has("landing");
      return route.fulfill({
        contentType: "text/html",
        headers: { "content-security-policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:" },
        body: landing ? "<main><h1>Codex</h1><form><textarea></textarea></form></main>" : surface
      });
    });
    const page = await context.newPage();
    const browserSession = await context.browser().newBrowserCDPSession();
    const { id } = await browserSession.send("Extensions.loadUnpacked", { path: extension });
    const go = path => page.goto("https://chatgpt.com" + path);
    const push = pathname => page.evaluate(p => history.pushState({}, "", p), pathname);

    await go("/codex/tasks/sample");
    const { targetInfos } = await browserSession.send("Target.getTargets", { filter: [{ type: "tab" }] });
    const { targetId } = targetInfos.find(tab => tab.url === page.url());
    const toggle = () => browserSession.send("Extensions.triggerAction", { id, targetId });
    await waitForPaint(page, true);
    for (const scheme of ["dark", "light"]) {
      await page.emulateMedia({ colorScheme: scheme });
      const css = await painted(page);
      assert.match(css, imageName);
      assert.match(css, scheme === "dark" ? /24, 19, 27/ : /252, 246, 242/);
      const image = await page.locator("main").evaluate(async el => {
        const url = /url\("([^"]+)"\)/.exec(getComputedStyle(el).backgroundImage)[1];
        const image = new Image();
        image.src = url;
        await image.decode();
        return image.naturalWidth;
      });
      assert.ok(image >= 800);
    }
    await page.emulateMedia({ forcedColors: "active" });
    await waitForPaint(page, false);
    await page.emulateMedia({ forcedColors: "none" });
    await waitForPaint(page, true);
    await page.emulateMedia({ contrast: "more" });
    await waitForPaint(page, false);
    await page.emulateMedia({ contrast: "no-preference" });
    assert.equal(await page.locator(".turns").evaluate(e => getComputedStyle(e).backgroundColor), "rgba(0, 0, 0, 0)");
    assert.equal(await page.locator("pre").first().evaluate(e => getComputedStyle(e).backgroundColor), "rgb(111, 121, 131)");
    await page.locator("textarea").fill("Local sample");
    await page.locator(".turns").evaluate(el => { el.scrollTop = 500; });
    assert.ok(await page.locator(".turns").evaluate(el => el.scrollTop > 0));
    assert.equal(await page.locator("textarea").inputValue(), "Local sample");

    await toggle(); await waitForPaint(page, false);
    await toggle(); await waitForPaint(page, true);
    await push("/c/unrelated"); await waitForPaint(page, false);
    await page.goBack(); await waitForPaint(page, true);
    await go("/codex?landing=1"); await waitForPaint(page, false);
    await go("/codex?view=task"); await waitForPaint(page, true);
    // A user-selected Work conversation can lack the legacy turn markers.
    await go("/c/alternate-markup?landing=1"); await toggle(); await waitForPaint(page, true);
    await go("/c/work-chat"); await waitForPaint(page, false);
    await toggle(); await waitForPaint(page, true);
    assert.doesNotMatch(await painted(page), /__MSG_/);
    await toggle(); await waitForPaint(page, false);
    await toggle(); await waitForPaint(page, true);
    await push("/c/another-chat"); await waitForPaint(page, false);
    await page.goBack(); await waitForPaint(page, false);
    await toggle(); await waitForPaint(page, true);
    await page.reload(); await waitForPaint(page, false);
    await go("/"); await toggle(); await waitForPaint(page, false);
    await push("/codex/tasks/from-home"); await toggle(); await waitForPaint(page, true);
    await go("/settings/"); await toggle(); await waitForPaint(page, false);
    await page.goto("https://example.test/c/not-chatgpt"); await toggle(); await waitForPaint(page, false);
    await go("/codex/tasks/sample");
    await waitForPaint(page, true);
    await browserSession.send("Extensions.uninstall", { id });
    await page.reload(); await waitForPaint(page, false);
    console.log("Browser artwork, dark/light, keyboard, scrolling, toolbar, routing and removal passed.");
  } finally {
    await context.close();
  }
}
run().catch(error => { console.error(error); process.exitCode = 1; });
