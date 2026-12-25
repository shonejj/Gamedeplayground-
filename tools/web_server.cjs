// A small web server for the browser tests, which packs files the way GitHub Pages does: text and .wasm, but
// not the game's packages. It counts what it sends.
const fs = require("fs"), http = require("http"), path = require("path"), zlib = require("zlib");

const types = {
  ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".json": "application/json",
  ".webp": "image/webp", ".ogg": "audio/ogg", ".m4a": "audio/mp4",
};
const packs = new Set([".html", ".js", ".wasm", ".json"]);

// Give it the folder of the game, and after how many bytes a second to hold back (0: as fast as possible).
exports.serve = (root, speed = 0) => new Promise((ready) => {
  const sent = new Map(), packed = new Map();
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
      if (!err) head["content-length"] = data.length;
      res.writeHead(err ? 404 : 200, head);
      if (err) return res.end();
      const name = path.relative(root, file);
      sent.set(name, (sent.get(name) || 0) + data.length);
      if (!speed) return res.end(data);
      const piece = Math.max(Math.round(speed / 20), 1024);
      for (let at = 0; at < data.length && !res.destroyed; at += piece) {
        res.write(data.subarray(at, at + piece));
        await new Promise((next) => setTimeout(next, 50));
      }
      res.end();
    });
  });
  server.listen(0, () => ready({ url: `http://127.0.0.1:${server.address().port}/`, sent, close: () => server.close(), server }));
});
