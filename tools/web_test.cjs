// Opens a web build in a real browser as a computer and as a phone, and checks that it starts, that
// the title screen can be left, and that the keyboard and the on-screen joystick both move the player.
//   node tools/web_test.cjs build/web [folder for screenshots]
const { chromium, devices } = require("playwright");
const fs = require("fs"), http = require("http"), path = require("path");

const [root, shots] = process.argv.slice(2);
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };
const server = http.createServer((req, res) => {
  const file = path.join(root, path.normalize(req.url.split("?")[0]).replace(/\/$/, "/index.html"));
  fs.readFile(file, (err, data) => {
    res.writeHead(err ? 404 : 200, { "content-type": types[path.extname(file)] || "application/octet-stream" });
    res.end(data);
  });
});

// Share of the middle of the screen that differs between two pictures, measured in the browser.
const changed = (page, a, b) => page.evaluate(async (urls) => {
  const [p, q] = await Promise.all(urls.map(async (u) => {
    const img = await createImageBitmap(await (await fetch(u)).blob());
    const c = new OffscreenCanvas(img.width, img.height).getContext("2d");
    c.drawImage(img, 0, 0);
    return c.getImageData(img.width * 0.3, img.height * 0.3, img.width * 0.4, img.height * 0.4).data;
  }));
  let n = 0;
  for (let i = 0; i < p.length; i += 4) n += Math.abs(p[i] - q[i]) + Math.abs(p[i + 1] - q[i + 1]) > 24;
  return n / (p.length / 4);
}, [a, b].map((x) => "data:image/png;base64," + x.toString("base64")));

// Test machines draw without a graphics card, a few pictures a second, so wait for pictures, not time.
const frames = (page, count) => page.evaluate((n) => new Promise((done) => {
  const step = () => (n-- > 0 ? requestAnimationFrame(step) : done());
  step();
}), count);

async function run(browser, url, name, options, start, move) {
  const context = await browser.newContext(options);
  const page = await context.newPage();
  const log = [];
  page.on("console", (m) => log.push(m.text()));
  page.on("pageerror", (e) => log.push("ERROR " + e));
  const opened = Date.now();
  await page.goto(url);
  for (let i = 0; i < 120 && !log.some((l) => l.includes("GAME_READY")); i++) await page.waitForTimeout(250);
  const ready = (Date.now() - opened) / 1000;
  const shot = (n) => page.screenshot(shots ? { path: `${shots}/web_${name}_${n}.png` } : {});
  await frames(page, 4);
  await shot(0);
  await start(page);
  await frames(page, 18);
  const before = await shot(1);
  await frames(page, 3);
  const idle = await shot(2);
  await move(context, page);
  const after = await shot(3);
  const still = await changed(page, before, idle), moved = await changed(page, idle, after);
  await context.close();
  const errors = log.filter((l) => /ERROR/.test(l) && !/GL Driver Message/.test(l));
  const ok = log.some((l) => l.includes("GAME_READY")) && !errors.length && moved > 0.2 && moved > still * 2;
  console.log(`${ok ? "OK  " : "FAIL"} ${name}: picture changed ${(still * 100).toFixed(1)}% idle, ${(moved * 100).toFixed(1)}% moving, ready after ${ready.toFixed(1)} s`);
  errors.slice(0, 5).forEach((e) => console.log("     " + e));
  return ok;
}

const tapStart = (page) => {
  const { width, height } = page.viewportSize();
  return page.touchscreen.tap(width / 2, height * (625 / 720));
};

async function dragStick(context, page) {
  const { width, height } = page.viewportSize();
  const touch = await context.newCDPSession(page);
  const send = (type, dx) => touch.send("Input.dispatchTouchEvent", {
    type, touchPoints: type === "touchEnd" ? [] : [{ x: (170 / 720) * height + dx, y: height * (575 / 720), id: 1 }],
  });
  await send("touchStart", 0);
  for (let dx = 8; dx <= 48; dx += 8) { await send("touchMove", dx); await frames(page, 1); }
  await frames(page, 11);
  await send("touchEnd");
}

server.listen(0, async () => {
  const url = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
  // Drawn without a graphics card, so at one pixel per point instead of the phone's three.
  const { defaultBrowserType, ...phone } = { ...devices["iPhone 13 landscape"], deviceScaleFactor: 1 };
  const results = [
    await run(browser, url, "desktop", { viewport: { width: 1280, height: 720 } }, (page) => page.keyboard.press("Enter"), async (_c, page) => {
      await page.keyboard.down("d");
      await frames(page, 11);
      await page.keyboard.up("d");
    }),
    await run(browser, url, "phone", phone, tapStart, dragStick),
  ];
  await browser.close();
  server.close();
  process.exit(results.every(Boolean) ? 0 : 1);
});
