// What the browser version costs, counted while it runs: what is downloaded, how long the page is too busy
// to answer, how much memory the game, its pictures and its models take, and how many shaders are prepared.
// LIST=1 also names the biggest pictures and models.
//   node tools/web_measure.cjs build/web [phone|desktop] [seconds to play] [?look=2 or other settings]
// Speed itself says little on a machine without a graphics card. These numbers are the same everywhere.
const { chromium, devices } = require("playwright");
const { serve } = require("./web_server.cjs");
const { watch, state } = require("./web_watch.cjs");

const [root, kind = "phone", seconds = "20", settings = ""] = process.argv.slice(2);

const mb = (bytes) => (bytes / 1e6).toFixed(1).padStart(6) + " MB";

(async () => {
  const { url, sent, close } = await serve(root);
  const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
  const { defaultBrowserType, ...phone } = { ...devices["iPhone 13 landscape"], deviceScaleFactor: 0.6 };
  const context = await browser.newContext(kind === "phone" ? phone : { viewport: { width: 960, height: 540 }, deviceScaleFactor: 0.5 });
  await context.addInitScript(watch);
  for (const visit of ["first visit", "second visit"]) {
    const page = await context.newPage();
    page.setDefaultTimeout(300000);
    page.on("console", (m) => { if (/ERROR/.test(m.text()) && !/GL Driver/.test(m.text())) console.log(m.text().slice(0, 300)); });
    sent.clear();
    const from = Date.now();
    await page.goto(url + settings);
    await page.waitForSelector("#cover.gone", { state: "attached" });
    const ready = (Date.now() - from) / 1000;
    await page.evaluate(() => { window.tally.ready = performance.now(); });
    const first = await state(page);
    console.log(`\n${visit}, ${kind}: can play after ${ready.toFixed(1)} s`);
    let total = 0;
    for (const [name, bytes] of sent) { total += bytes; if (bytes > 1e5) console.log(`  ${mb(bytes)}  ${name}`); }
    console.log(`  ${mb(total)}  downloaded in ${sent.size} files`);
    const blocked = first.busy.reduce((sum, [, ms]) => sum + Math.max(ms - 50, 0), 0);
    const marks = await page.evaluate(() => performance.getEntriesByType("mark").map((m) => `${(m.startTime / 1000).toFixed(1)} ${m.name}`));
    if (marks.length) console.log(`  ${marks.join(", ")}`);
    const longest = first.busy.slice().sort((a, b) => b[1] - a[1]).slice(0, 6);
    console.log(`  too busy to answer for ${(blocked / 1000).toFixed(1)} s; the longest: ${longest.map(([at, ms]) => `${ms} ms at ${(at / 1000).toFixed(1)}`).join(", ")}`);
    const memory = (s) => `game${mb(s.heap)}, scripts${mb(s.script)}, pictures${mb(s.pictures)}, models${mb(s.buffers)}, drawn into${mb(s.targets)}`;
    console.log(`  title: ${memory(first)}; ${first.programs} shaders`);
    if (visit === "first visit" && Number(seconds)) {
      await page.keyboard.press("Enter");
      await page.waitForTimeout(3000);
      const a = await state(page);
      await page.keyboard.down("w");
      await page.waitForTimeout(seconds * 1000);
      const b = await state(page);
      if (process.env.LIST) console.log("    " + (await page.evaluate(() => window.tally.biggest())).join("\n    "));
      const n = Math.max(b.frames - a.frames, 1);
      console.log(`  play:  ${memory(b)}; ${b.lateProgram} shaders late`);
      console.log(`  each picture: ${((b.draws - a.draws) / n).toFixed(0)} drawing steps, ${((b.corners - a.corners) / n / 3000).toFixed(0)} thousand triangles (${n} pictures)`);
    }
    await page.close();
  }
  await browser.close();
  close();
  process.exit(0);
})();
