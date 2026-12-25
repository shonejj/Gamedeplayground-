// Opens a web build in a real browser as a computer, as a phone and as a phone held upright (which gets
// the picture lying on its side), and checks that it starts, that the title screen can be left, and
// that the keyboard and the thumb both move the player. On the computer it then takes the graphics away,
// as a browser does when memory runs out, and checks that the game goes on in the same place by itself.
//   node tools/web_test.cjs build/web [folder for screenshots] [desktop|phone|upright...]
// Without a graphics card everything is drawn by the processor, so give it a few minutes.
// BROWSER=firefox or webkit (what iPhones use) tests that one, only as a computer. Firefox has 3D graphics
// only when it has a screen, so without one run it with xvfb-run.
const playwright = require("playwright");
const { devices } = playwright;
const fs = require("fs"), http = require("http"), path = require("path");

const [root, shots, ...only] = process.argv.slice(2);
const PATIENCE = 180; // seconds until the game has to be ready
const LONGEST = 420; // seconds for one device; a page too busy to answer would otherwise hold everything up
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };
const server = http.createServer((req, res) => {
  const file = path.join(root, path.normalize(req.url.split("?")[0]).replace(/\/$/, "/index.html"));
  fs.readFile(file, (err, data) => {
    res.writeHead(err ? 404 : 200, { "content-type": types[path.extname(file)] || "application/octet-stream" });
    res.end(data);
  });
});

// Test machines draw without a graphics card, a few pictures a second, so wait for pictures, not time.
const frames = (page, count) => page.evaluate((n) => new Promise((done) => {
  const step = () => (n-- > 0 ? requestAnimationFrame(step) : done());
  step();
}), count);

const distance = (a, b) => Math.hypot(...a.map((x, i) => x - b[i]));

// How much brightness differs across the picture, out of 255. Close to 0 means there is nothing to see.
async function contrast(page) {
  const picture = (await page.screenshot()).toString("base64");
  return page.evaluate(async (data) => {
    const image = new Image();
    image.src = "data:image/png;base64," + data;
    await image.decode();
    const small = Object.assign(document.createElement("canvas"), { width: 64, height: 36 }).getContext("2d");
    small.drawImage(image, 0, 0, 64, 36);
    const all = small.getImageData(0, 0, 64, 36).data.filter((_, i) => i % 4 === 1);
    const middle = all.reduce((a, b) => a + b, 0) / all.length;
    return Math.sqrt(all.reduce((a, b) => a + (b - middle) ** 2, 0) / all.length);
  }, picture);
}

async function comesBack(page) {
  await page.evaluate(() => {
    window.gameWas = true;
    document.querySelector("canvas").getContext("webgl2").getExtension("WEBGL_lose_context").loseContext();
  });
  const before = await page.evaluate(() => window.gamePlace);
  await page.waitForFunction(() => !window.gameWas && window.gamePlace, null, { polling: 500 });
  return distance(before, await page.evaluate(() => window.gamePlace)) < 30;
}

async function run(browser, url, name, options, start, move) {
  const context = await browser.newContext(options);
  const page = await context.newPage();
  const log = [];
  page.on("console", (m) => log.push(m.text()));
  page.on("pageerror", (e) => log.push("ERROR " + e));
  page.on("dialog", (d) => { log.push(`ERROR a box in the way: ${d.message()}`); d.dismiss(); });
  const opened = Date.now();
  await page.addInitScript(() => { window.gameWatched = true; });
  await page.goto(url);
  page.setDefaultTimeout(PATIENCE * 1000);
  await page.waitForSelector("#cover.gone, #cover.trouble", { state: "attached" });
  const ready = (Date.now() - opened) / 1000;
  const trouble = await page.evaluate(() => {
    const cover = document.getElementById("cover");
    return cover.classList.contains("trouble") ? cover.innerText.replace(/\s+/g, " ") : "";
  });
  if (trouble) throw new Error(`the page says: ${trouble}`);
  const shot = (n) => shots && page.screenshot({ path: `${shots}/web_${name}_${n}.png` });
  await shot("title");
  await start(page);
  await page.waitForFunction(() => window.gamePlace);
  await frames(page, 3);
  const from = await page.evaluate(() => window.gamePlace);
  await move(context, page);
  const to = await page.evaluate(() => window.gamePlace);
  const moved = distance(from, to);
  await shot("game");
  const seen = await contrast(page);
  if (seen < 12) log.push("ERROR there is hardly anything in the picture");
  if (name === "desktop" && !(await comesBack(page))) log.push("ERROR did not go on where it was");
  await context.close();
  // Test machines have no loudspeakers, which Firefox complains about (MEDIASINK).
  const errors = log.filter((l) => /ERROR/.test(l) && !/GL Driver Message|MEDIASINK/.test(l));
  const ok = !errors.length && moved > 1;
  console.log(`${ok ? "OK  " : "FAIL"} ${name}: ready after ${ready.toFixed(0)} s, moved ${moved.toFixed(1)} m, contrast ${seen.toFixed(0)}, took ${((Date.now() - opened) / 1000).toFixed(0)} s`);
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
  const kind = process.env.BROWSER || "chromium";
  if (kind !== "chromium") only.splice(0, only.length, "desktop"); // fingers need Chromium
  const browser = await playwright[kind].launch({
    headless: kind !== "firefox",
    ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}),
  });
  // Drawn without a graphics card, so with few pixels: newer browsers take seconds for a big picture.
  const { defaultBrowserType, ...phone } = { ...devices["iPhone 13 landscape"], deviceScaleFactor: 0.6 };
  const { defaultBrowserType: _, ...upright } = { ...devices["iPhone 13"], deviceScaleFactor: 0.6 };
  const wanted = (name) => !only.length || only.includes(name);
  const byKey = async (_context, page) => {
    await page.keyboard.down("d");
    await frames(page, 11);
    await page.keyboard.up("d");
  };
  const tests = [
    ["desktop", { viewport: { width: 960, height: 540 }, deviceScaleFactor: 0.5 }, (page) => page.keyboard.press("Enter"), byKey],
    ["phone", phone, tapStart, dragStick],
    ["upright", upright, tapStart, dragStick],
  ].filter(([name]) => wanted(name));
  const inTime = (t) => Promise.race([
    run(browser, url + "?look=3", ...t).catch((e) => console.log(`FAIL ${t[0]}: ${e.message}`)),
    new Promise((done) => setTimeout(() => done(console.log(`FAIL ${t[0]}: not done after ${LONGEST} s`)), LONGEST * 1000)),
  ]);
  // One after the other: drawing takes every core already.
  const results = [];
  for (const t of tests) results.push(await inTime(t));
  await browser.close();
  server.close();
  process.exit(results.every(Boolean) ? 0 : 1);
});
