// Takes the painted mountains out of the web page's loading picture and saves them for the apps, which
// show them while they start. Only needed after changing the picture in game/mountain/web/page.html.
//   node tools/loading_picture.cjs
const { chromium } = require("playwright");
const fs = require("fs"), path = require("path");
const folder = path.join(__dirname, "../game/mountain");
const page = fs.readFileSync(path.join(folder, "web/page.html"), "utf8");
const svg = page.match(/<svg[\s\S]*?<\/svg>/)[0].replace(/<g id="wing">[\s\S]*?<\/g>/, "");
const sky = page.match(/#cover \{[\s\S]*?background: ([^;]+);/)[1];
(async () => {
  const browser = await chromium.launch();
  const tab = await browser.newPage({ viewport: { width: 1600, height: 900 } });
  await tab.setContent(`<body style="margin:0;background:${sky}"><style>svg{position:absolute;inset:0;width:100%;height:100%}</style>${svg}`);
  await tab.screenshot({ path: path.join(folder, "ui/dawn.png") });
  await browser.close();
})();
