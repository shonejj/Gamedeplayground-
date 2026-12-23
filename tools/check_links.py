"""Check that every internal link and image in the built website exists.

    python3 tools/check_links.py site
"""
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlparse


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links, self.ids = [], set()

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        link = a.get("href") if tag in ("a", "link") else a.get("src") if tag in ("img", "script") else None
        if link:
            self.links.append(link)


root = Path(sys.argv[1]).resolve()
pages = {}
for f in root.rglob("*.html"):
    pages[f] = Page()
    pages[f].feed(f.read_text("utf-8"))
broken = []
for f, page in pages.items():
    if f.name == "404.html":  # uses absolute links that only work on the real address
        continue
    for link in page.links:
        u = urlparse(link)
        if u.scheme or u.netloc:
            continue
        target = (f.parent / unquote(u.path)).resolve() if u.path else f
        if target.is_dir():
            target /= "index.html"
        if not target.exists() or (u.fragment and target in pages and unquote(u.fragment) not in pages[target].ids):
            broken.append(f"{f.relative_to(root)} -> {link}")
print(f"{len(pages)} pages, {len(broken)} broken links")
print("\n".join(sorted(set(broken))))
sys.exit(bool(broken))
