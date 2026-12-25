// What the browser version costs, counted while it runs: what is downloaded, how long the page is too busy
// to answer, how much memory the game, its pictures and its models take, and how many shaders are prepared.
// LIST=1 also names the biggest pictures and models.
//   node tools/web_measure.cjs build/web [phone|desktop] [seconds to play] [?look=2 or other settings]
// Speed itself says little on a machine without a graphics card. These numbers are the same everywhere.
const { chromium, devices } = require("playwright");
const { serve } = require("./web_server.cjs");

const [root, kind = "phone", seconds = "20", settings = ""] = process.argv.slice(2);

// Runs in the page before anything else and keeps count.
function watch() {
  window.gameWatched = true;
  const t = (window.tally = {
    pictures: 0, buffers: 0, targets: 0, programs: 0, lateProgram: 0, draws: 0, corners: 0, busy: [], ready: 0,
    reads: 0, uploads: 0,
  });
  new PerformanceObserver((list) => {
    for (const e of list.getEntries()) t.busy.push([Math.round(e.startTime), Math.round(e.duration)]);
  }).observe({ type: "longtask", buffered: true });
  const memory = Object.getOwnPropertyDescriptor(WebAssembly.Memory.prototype, "buffer");
  Object.defineProperty(WebAssembly.Memory.prototype, "buffer", {
    get() { window.gameMemory = this; return memory.get.call(this); },
  });
  window.gameHeap = () => (window.gameMemory ? memory.get.call(window.gameMemory).byteLength : 0);
  const beat = () => { t.frames = (t.frames || 0) + 1; requestAnimationFrame(beat); };
  requestAnimationFrame(beat);

  const gl = WebGL2RenderingContext.prototype;
  const wrap = (name, before) => {
    const real = gl[name];
    gl[name] = function (...args) { before.call(this, args); return real.apply(this, args); };
  };
  const bits = {
    0x8058: 32, 0x8C43: 32, 0x1908: 32, 0x8051: 24, 0x1907: 24, 0x8229: 8, 0x822B: 16, 0x881A: 64, 0x822F: 32, 0x822D: 16,
    0x8059: 32, 0x8C3A: 32, 0x8814: 128, 0x822E: 32, 0x81A5: 16, 0x81A6: 32, 0x8CAC: 32, 0x88F0: 32, 0x8CAD: 64, 0x1902: 32, 0x8D62: 16,
    0x8D70: 128, 0x8236: 32, 0x8234: 16, 0x823C: 64,
  };
  const texel = (format) => bits[format] || 32;
  const bound = {}, sizes = new Map();
  const note = (key, group, bytes) => { const old = sizes.get(key) || 0; sizes.set(key, bytes); t[group] += bytes - old; };
  const target = (x) => (x >= 0x8515 && x <= 0x851A ? 0x8513 : x);
  wrap("bindTexture", ([where, what]) => { bound[where] = what; });
  t.all = new Set();
  t.biggest = () => {
    const names = {};
    for (const x of t.all) {
      const bytes = x.tally ? Object.values(x.tally).reduce((a, b) => a + b, 0) : 0;
      if (bytes > 3e5) names[x.name] = (names[x.name] || 0) + bytes;
    }
    for (const [key, bytes] of sizes) if (bytes > 3e5) { const name = `model of ${(bytes / 1e6).toFixed(2)} MB`; names[name] = (names[name] || 0) + bytes; }
    return Object.entries(names).sort((a, b) => b[1] - a[1]).slice(0, 40).map(([name, bytes]) => `${(bytes / 1e6).toFixed(1)} ${name}`);
  };
  const picture = (where, level, layer, bytes, name) => {
    const what = bound[target(where)];
    if (!what) return;
    if (!what.tally) { what.tally = {}; t.all.add(what); }
    if (level === 0) what.name = name;
    const key = level + ":" + layer;
    t.pictures += bytes - (what.tally[key] || 0);
    what.tally[key] = bytes;
  };
  wrap("texImage2D", (a) => { if (a.length >= 9) { picture(a[0], a[1], a[0], a[3] * a[4] * texel(a[2]) / 8, `${a[3]}x${a[4]} 0x${a[2].toString(16)}`); if (a[8]) t.uploads++; } });
  wrap("texImage3D", (a) => picture(a[0], a[1], 0, a[3] * a[4] * a[5] * texel(a[2]) / 8, `${a[3]}x${a[4]}x${a[5]} 0x${a[2].toString(16)}`));
  wrap("compressedTexImage2D", (a) => { picture(a[0], a[1], a[0], a.length > 7 && a[8] ? a[8] : a[6].byteLength || a[6], `${a[3]}x${a[4]} packed 0x${a[2].toString(16)}`); t.uploads++; });
  wrap("compressedTexImage3D", (a) => { picture(a[0], a[1], 0, a.length > 8 && a[9] ? a[9] : a[7].byteLength || a[7], `${a[3]}x${a[4]}x${a[5]} packed 0x${a[2].toString(16)}`); t.uploads++; });
  wrap("texStorage2D", (a) => { let all = 0; for (let i = 0; i < a[1]; i++) all += Math.max(1, a[3] >> i) * Math.max(1, a[4] >> i) * texel(a[2]) / 8; picture(a[0], 0, 0, all, `${a[3]}x${a[4]} stored 0x${a[2].toString(16)}`); });
  wrap("texStorage3D", (a) => { let all = 0; for (let i = 0; i < a[1]; i++) all += Math.max(1, a[3] >> i) * Math.max(1, a[4] >> i) * a[5] * texel(a[2]) / 8; picture(a[0], 0, 0, all, `${a[3]}x${a[4]}x${a[5]} stored 0x${a[2].toString(16)}`); });
  wrap("deleteTexture", ([what]) => { t.all.delete(what); if (what && what.tally) { for (const b of Object.values(what.tally)) t.pictures -= b; what.tally = null; } });
  let vertexArray = null;
  wrap("bindVertexArray", ([what]) => { vertexArray = what; });
  wrap("bindBuffer", ([where, what]) => { if (where === 0x8893 && vertexArray) vertexArray.elements = what; else bound["b" + where] = what; });
  wrap("bufferData", ([where, data, , , length]) => {
    const what = where === 0x8893 && vertexArray ? vertexArray.elements : bound["b" + where];
    if (what) note(what, "buffers", length || (typeof data === "number" ? data : data ? data.byteLength : 0));
  });
  wrap("deleteBuffer", ([what]) => { if (what) { note(what, "buffers", 0); sizes.delete(what); } });
  wrap("bindRenderbuffer", ([, what]) => { bound.target = what; });
  wrap("renderbufferStorage", ([, format, w, h]) => note(bound.target, "targets", w * h * texel(format) / 8));
  wrap("renderbufferStorageMultisample", ([, samples, format, w, h]) => note(bound.target, "targets", w * h * samples * texel(format) / 8));
  wrap("deleteRenderbuffer", ([what]) => { if (what) { note(what, "targets", 0); sizes.delete(what); } });
  wrap("linkProgram", () => { t.programs++; if (t.ready) t.lateProgram++; });
  wrap("readPixels", () => { t.reads++; });
  for (const [name, count, many] of [["drawArrays", 2, 0], ["drawElements", 1, 0], ["drawArraysInstanced", 2, 3], ["drawElementsInstanced", 1, 4]]) {
    wrap(name, (a) => { t.draws++; t.corners += a[count] * (many ? a[many] : 1); });
  }
}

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
    const state = () => page.evaluate(() => ({ ...window.tally, all: null, heap: window.gameHeap(), script: performance.memory ? performance.memory.usedJSHeapSize : 0, busy: window.tally.busy }));
    const first = await state();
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
      const a = await state();
      await page.keyboard.down("w");
      await page.waitForTimeout(seconds * 1000);
      const b = await state();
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
