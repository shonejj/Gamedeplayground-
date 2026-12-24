// Opens a web build in a real browser as a computer, as a phone and as a phone held upright (which gets
// the picture lying on its side), and checks that it starts, that the title screen can be left, and
// that the keyboard and the thumb both move the player.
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

// Share of the middle of the screen that differs between two pictures, measured in the browser. The
// pictures are made very small first: glitter, falling snow and far woods average out, a moving view does not.
const changed = (page, a, b) => page.evaluate(async (urls) => {
  const [p, q] = await Promise.all(urls.map(async (u) => {
    const img = await createImageBitmap(await (await fetch(u)).blob());
    const c = new OffscreenCanvas(64, 36).getContext("2d");
    c.imageSmoothingQuality = "high";
    c.drawImage(img, img.width * 0.2, img.height * 0.15, img.width * 0.6, img.height * 0.6, 0, 0, 64, 36);
    return c.getImageData(0, 0, 64, 36).data;
  }));
  let n = 0;
  for (let i = 0; i < p.length; i += 4) n += Math.abs(p[i] - q[i]) + Math.abs(p[i + 1] - q[i + 1]) > 20;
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
  await page.waitForSelector("#cover.gone", { state: "attached" });
  const ready = (Date.now() - opened) / 1000;
  const shot = (n) => page.screenshot(shots ? { path: `${shots}/web_${name}_${n}.png` } : {});
  await frames(page, 4);
  await shot(0);
  await start(page);
  // The view flies down to the player and then rests.
  await frames(page, 16);
  let idle = await shot(1), still = 1;
  for (let i = 0; i < 12 && still > 0.05; i++) {
    const before = idle;
    await frames(page, 3);
    idle = await shot(2);
    still = await changed(page, before, idle);
  }
  await move(context, page);
  const moved = await changed(page, idle, await shot(3));
  await context.close();
  const errors = log.filter((l) => /ERROR/.test(l) && !/GL Driver Message/.test(l));
  const ok = log.some((l) => l.includes("GAME_READY")) && !errors.length && moved > 0.2 && moved > still * 2;
  console.log(`${ok ? "OK  " : "FAIL"} ${name}: picture changed ${(still * 100).toFixed(1)}% idle, ${(moved * 100).toFixed(1)}% moving, ready after ${ready.toFixed(1)} s`);
  errors.slice(0, 5).forEach((e) => console.log("     " + e));
  return ok;
}

// A place on the picture, as parts of its width and height, on the page.
const spot = (page, x, y) => {
  const { width, height } = page.viewportSize();
  return height > width ? { x: width * (1 - y), y: height * x } : { x: width * x, y: height * y };
};

const tapStart = async (page) => {
  const at = spot(page, 0.5, 625 / 720);
  await page.touchscreen.tap(at.x, at.y);
};

async function dragStick(context, page) {
  const touch = await context.newCDPSession(page);
  const send = (type, dx) => touch.send("Input.dispatchTouchEvent", {
    type, touchPoints: type === "touchEnd" ? [] : [{ ...spot(page, 0.2 + dx, 0.6), id: 1 }],
  });
  await send("touchStart", 0);
  for (let dx = 0.01; dx <= 0.08; dx += 0.014) { await send("touchMove", dx); await frames(page, 1); }
  await frames(page, 11);
  await send("touchEnd");
}

server.listen(0, async () => {
  const url = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
  // Drawn without a graphics card, so at one pixel per point instead of the phone's three.
  const { defaultBrowserType, ...phone } = { ...devices["iPhone 13 landscape"], deviceScaleFactor: 1 };
  const { defaultBrowserType: _, ...upright } = { ...devices["iPhone 13"], deviceScaleFactor: 1 };
  const results = await Promise.all([
    run(browser, url + "?look=3", "desktop", { viewport: { width: 960, height: 540 } }, (page) => page.keyboard.press("Enter"), async (_c, page) => {
      await page.keyboard.down("d");
      await frames(page, 11);
      await page.keyboard.up("d");
    }),
    run(browser, url + "?look=3", "phone", phone, tapStart, dragStick),
  ]);
  results.push(await run(browser, url + "?look=3", "upright", upright, tapStart, dragStick));
  await browser.close();
  server.close();
  process.exit(results.every(Boolean) ? 0 : 1);
});
