// Opens a web build in a real browser and checks that nothing brings it down:
//   desktop   starts, the title can be left, the keyboard moves the player; then the graphics are taken away, as
//             a browser does when memory runs out, and the game goes on in the same place by itself
//   phone     the same with a thumb; the graphics go three times, and it comes back with a lighter picture
//   upright   a phone held upright, which gets the picture lying on its side
//   rough     a net that breaks off, reloads in the middle of it, and a browser that keeps nothing; pictures of the
//             opening after 0.1, 0.5, 1 and 3 seconds
//   long      plays for MINUTES (2) of the game's time and travels from flag to flag; memory must not grow
//   node tools/web_test.cjs build/web [folder for screenshots] [desktop|phone|upright|rough|long...]
// Without a graphics card everything is drawn by the processor, so give it a few minutes.
// BROWSER=firefox or webkit (what iPhones use) tests that one, only as a computer. Firefox has 3D graphics
// only when it has a screen, so without one run it with xvfb-run.
const playwright = require("playwright");
const { devices } = playwright;
const { serve } = require("./web_server.cjs");
const { watch, state } = require("./web_watch.cjs");

const [root, shots, ...only] = process.argv.slice(2);
const PATIENCE = 180; // seconds until the game has to be ready
const LONGEST = 480; // seconds for one device; a page too busy to answer would otherwise hold everything up
const MINUTES = Number(process.env.MINUTES || 2);
const mb = (bytes) => (bytes / 1e6).toFixed(0);

// Test machines draw without a graphics card, a few pictures a second, so wait for pictures, not time.
const frames = (page, count) => page.evaluate((n) => new Promise((done) => {
  const step = () => (n-- > 0 ? requestAnimationFrame(step) : done());
  step();
}), count);
const distance = (a, b) => Math.hypot(...a.map((x, i) => x - b[i]));
const place = (page) => page.evaluate(() => window.gamePlace);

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

// Waits until the game can be seen. Says so when the page tells about trouble instead.
async function isReady(page) {
  await page.waitForSelector("#cover.gone, #cover.trouble", { state: "attached" });
  const trouble = await page.evaluate(() => {
    const cover = document.getElementById("cover");
    return cover.classList.contains("trouble") ? cover.innerText.replace(/\s+/g, " ") : "";
  });
  if (trouble) throw new Error(`the page says: ${trouble}`);
}

// Takes the graphics away. The page loads again by itself, and the game goes on without the title.
async function comesBack(page) {
  const before = await place(page);
  await page.evaluate(() => {
    window.gameWas = true;
    document.querySelector("canvas").getContext("webgl2").getExtension("WEBGL_lose_context").loseContext();
  });
  await page.waitForFunction(() => !window.gameWas && window.gamePlace, null, { polling: 500 });
  return distance(before, await place(page)) < 30;
}

async function open(browser, options, log, settings = "") {
  const context = await browser.newContext(options);
  await context.addInitScript(watch);
  const page = await context.newPage();
  page.setDefaultTimeout(PATIENCE * 1000);
  page.on("console", (m) => log.push(m.text()));
  page.on("pageerror", (e) => log.push("ERROR " + e));
  page.on("dialog", (d) => { log.push(`ERROR a box in the way: ${d.message()}`); d.dismiss(); });
  return { context, page, settings };
}

const shot = (page, name) => shots && page.screenshot({ path: `${shots}/web_${name}.png` });

// Starts, leaves the title, moves.
async function play(browser, url, name, options, start, move, log) {
  const { context, page } = await open(browser, options, log);
  const opened = Date.now();
  await page.goto(url + (name === "phone" ? "" : "?look=3")); // the phone finds out by itself what it can do
  await isReady(page);
  const ready = (Date.now() - opened) / 1000;
  await shot(page, name + "_title");
  await start(page);
  await page.waitForFunction(() => window.gamePlace);
  await frames(page, 3);
  const from = await place(page);
  await move(context, page);
  const moved = distance(from, await place(page));
  if (moved <= 1) log.push("ERROR the player does not move");
  await shot(page, name + "_game");
  const seen = await contrast(page);
  if (seen < 12) log.push("ERROR there is hardly anything in the picture");
  if (name === "desktop" && !(await comesBack(page))) log.push("ERROR did not go on where it was");
  if (name === "phone") {
    for (const time of ["first", "second"]) {
      if (!(await comesBack(page))) log.push(`ERROR did not go on where it was, the ${time} time`);
      const now = await page.evaluate(() => window.gameLook);
      if (now !== 3) log.push(`ERROR a picture as rich as before (${now})`);
    }
    // The third time it waits for a tap, so that a phone never goes round in circles.
    await page.evaluate(() => document.querySelector("canvas").getContext("webgl2").getExtension("WEBGL_lose_context").loseContext());
    await page.waitForSelector("#cover.trouble");
    await shot(page, name + "_trouble");
  }
  await context.close();
  return `ready after ${ready.toFixed(0)} s, moved ${moved.toFixed(1)} m, contrast ${seen.toFixed(0)}`;
}

// A bad net, an impatient player, a browser that keeps nothing.
async function rough(browser, server, options, log) {
  const { context, page } = await open(browser, options, log);
  server.speed = 3e6;
  await page.goto(server.url, { waitUntil: "commit" });
  const from = Date.now();
  for (const at of [100, 500, 1000, 3000]) {
    await page.waitForTimeout(Math.max(at - (Date.now() - from), 0));
    await shot(page, `opening_${at}`);
  }
  await page.reload({ waitUntil: "commit" });
  await page.waitForTimeout(700);
  await page.reload({ waitUntil: "commit" });
  server.speed = 0;
  server.breaks = 2; // the next two big files break off in the middle
  await isReady(page);
  const look = await page.evaluate(() => window.gameLook);
  if (look !== -1) log.push(`ERROR reloading is no crash, but it starts with look ${look}`);
  if (server.breaks) log.push("ERROR nothing broke off, so this tested nothing");
  await context.close();

  const forgetful = await open(browser, options, log);
  await forgetful.context.addInitScript(() => {
    for (const name of ["localStorage", "sessionStorage", "indexedDB", "caches"]) {
      Object.defineProperty(window, name, { get() { throw new DOMException("not here", "SecurityError"); } });
    }
  });
  await forgetful.page.goto(server.url + "?look=3");
  await isReady(forgetful.page);
  await forgetful.page.keyboard.press("Enter");
  await forgetful.page.waitForFunction(() => window.gamePlace);
  await forgetful.context.close();
  return "survived a broken net, two reloads and a browser that keeps nothing";
}

// Plays and travels, and watches the memory.
async function long(browser, url, options, log) {
  const { context, page } = await open(browser, options, log);
  await page.goto(url + "?look=3");
  await isReady(page);
  await page.keyboard.press("Enter");
  await page.waitForFunction(() => window.gamePlace);
  const until = MINUTES * 60 / 0.133; // the game goes on by at most this much in one picture
  const seen = [];
  let travels = 0, been = 0;
  for (let round = 0; been < until; round++) {
    for (const key of ["w", "Space", "a", "d"]) {
      await page.keyboard.down(key);
      await frames(page, 25);
      await page.keyboard.up(key);
      been += 25;
    }
    const from = await place(page);
    await page.keyboard.press("m");
    await frames(page, 6);
    for (let i = 0; i <= round % 5; i++) { await page.keyboard.press("ArrowRight"); await frames(page, 2); }
    await page.keyboard.press("Enter");
    await frames(page, 30);
    been += 40;
    const to = await place(page);
    if (distance(from, to) > 60) travels++;
    const s = await state(page);
    seen.push(s.heap + s.script + s.pictures + s.buffers + s.targets);
    if (process.env.LIST) console.log(`  ${been} pictures: game ${mb(s.heap)}, scripts ${mb(s.script)}, pictures ${mb(s.pictures)}, models ${mb(s.buffers)}, drawn into ${mb(s.targets)} MB, ${s.lateProgram} late shaders, at ${to.map(Math.round)}`);
  }
  const half = Math.floor(seen.length / 2);
  const most = (list) => Math.max(...list);
  const grown = most(seen.slice(half)) - most(seen.slice(0, half));
  if (grown > 25e6) log.push(`ERROR the memory grew by ${mb(grown)} MB in the second half`);
  if (MINUTES >= 2 && !travels) log.push("ERROR never got to another flag");
  await context.close();
  return `${(been * 0.133 / 60).toFixed(1)} minutes, ${travels} travels, at most ${mb(most(seen))} MB, ${mb(grown)} MB more in the second half`;
}

// A place on the picture, as parts of its width and height, on the page.
const spot = (page, x, y) => {
  const { width, height } = page.viewportSize();
  return height > width ? { x: width * (1 - y), y: height * x } : { x: width * x, y: height * y };
};

const tapStart = async (page) => {
  const at = spot(page, 0.5, 0.645); // the big button, see _arrange() in ui/menu.gd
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

(async () => {
  const server = await serve(root);
  const url = server.url;
  const kind = process.env.BROWSER || "chromium";
  if (kind !== "chromium") only.splice(0, only.length, "desktop"); // fingers need Chromium
  const browser = await playwright[kind].launch({
    headless: kind !== "firefox",
    ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}),
  });
  // Drawn without a graphics card, so with few pixels: newer browsers take seconds for a big picture.
  const { defaultBrowserType, ...phone } = { ...devices["iPhone 13 landscape"], deviceScaleFactor: 0.6 };
  const { defaultBrowserType: _, ...upright } = { ...devices["iPhone 13"], deviceScaleFactor: 0.6 };
  const computer = { viewport: { width: 960, height: 540 }, deviceScaleFactor: 0.5 };
  const byKey = async (_context, page) => {
    await page.keyboard.down("d");
    await frames(page, 11);
    await page.keyboard.up("d");
  };
  const enter = (page) => page.keyboard.press("Enter");
  const tests = {
    desktop: (log) => play(browser, url, "desktop", computer, enter, byKey, log),
    phone: (log) => play(browser, url, "phone", phone, tapStart, dragStick, log),
    upright: (log) => play(browser, url, "upright", upright, tapStart, dragStick, log),
    rough: (log) => rough(browser, server, phone, log),
    long: (log) => long(browser, url, { viewport: { width: 480, height: 270 }, deviceScaleFactor: 0.5 }, log),
  };
  // One after the other: drawing takes every core already.
  let isFine = true;
  for (const name of only.length ? only : Object.keys(tests)) {
    const log = [], from = Date.now(), most = LONGEST + (name === "long" ? MINUTES * 600 : 0);
    const what = await Promise.race([
      tests[name](log).catch((e) => { log.push("ERROR " + e.message); return ""; }),
      new Promise((done) => setTimeout(() => done(log.push(`ERROR not done after ${most} s`) && ""), most * 1000)),
    ]);
    // Test machines have no loudspeakers, which Firefox complains about (MEDIASINK).
    const errors = log.filter((l) => /ERROR/.test(l) && !/GL Driver Message|MEDIASINK/.test(l));
    console.log(`${errors.length ? "FAIL" : "OK  "} ${name}: ${what}, took ${((Date.now() - from) / 1000).toFixed(0)} s`);
    errors.slice(0, 5).forEach((e) => console.log("     " + e.slice(0, 300)));
    isFine = isFine && !errors.length;
  }
  await browser.close();
  server.close();
  process.exit(isFine ? 0 : 1);
})();
