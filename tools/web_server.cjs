// A small web server for the browser tests, which packs files the way GitHub Pages does: text and .wasm, but
// not the game's packages. It counts what it sends.
const fs = require("fs"), http = require("http"), path = require("path"), zlib = require("zlib");

const types = {
  ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".json": "application/json",
  ".webp": "image/webp", ".ogg": "audio/ogg", ".m4a": "audio/mp4",
};
const packs = new Set([".html", ".js", ".wasm", ".json"]);

// Give it the folder of the game. Of what it returns, speed holds back after so many bytes a second (0: as fast
// as possible), and so many of the next big files as breaks says are cut off in the middle.
exports.serve = (root) => new Promise((ready) => {
  const sent = new Map(), packed = new Map(), all = { sent, speed: 0, breaks: 0 };
  const server = http.createServer((req, res) => {
    const file = path.join(root, path.normalize(req.url.split("?")[0]).replace(/\/$/, "/index.html"));
    const kind = path.extname(file);
    fs.readFile(file, async (err, data) => {
      const head = { "content-type": types[kind] || "application/octet-stream", "cache-control": "max-age=600" };
      if (!err && packs.has(kind)) {
        if (!packed.has(file)) packed.set(file, zlib.gzipSync(data, { level: 6 }));
        data = packed.get(file);
        head["content-encoding"] = "gzip";
      }
      const part = !err && /^bytes=(\d+)-$/.exec(req.headers.range || "");
      if (part) {
        head["content-range"] = `bytes ${part[1]}-${data.length - 1}/${data.length}`;
        data = data.subarray(Number(part[1]));
      }
      if (!err) head["content-length"] = data.length;
      res.writeHead(err ? 404 : part ? 206 : 200, head);
      if (err) return res.end();
      const name = path.relative(root, file);
      sent.set(name, (sent.get(name) || 0) + data.length);
      if (all.breaks && data.length > 5e5 && !packs.has(kind)) {
        all.breaks--;
        res.write(data.subarray(0, data.length / 2));
        return setTimeout(() => res.destroy(), 300);
      }
      if (!all.speed) return res.end(data);
      for (let at = 0, piece; at < data.length && !res.destroyed; at += piece) {
        piece = all.speed ? Math.max(Math.round(all.speed / 20), 1024) : data.length;
        res.write(data.subarray(at, at + piece));
        await new Promise((next) => setTimeout(next, 50));
      }
      res.end();
    });
  });
  server.listen(0, () => ready(Object.assign(all, { url: `http://127.0.0.1:${server.address().port}/`, close: () => server.close() })));
});
