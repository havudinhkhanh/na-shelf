"""Dựng sẵn ảnh cho widget + biểu tượng app từ chính cảnh web (chạy trên máy dev, không chạy trên CI).
   python3 tools/render_assets.py   (cần: pip install playwright && playwright install chromium)"""
import asyncio, json, os, subprocess, sys, time, http.server, threading, functools
from playwright.async_api import async_playwright
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "web")
WA = os.path.join(ROOT, "NaWidget", "Assets.xcassets")
AA = os.path.join(ROOT, "NaShelf", "Assets.xcassets")
POSES = ["sit", "look", "groom", "loaf", "lie", "sleep", "stretch", "meow", "stand"]
SIZES = {"s": (510, 510, 0.64, 0.5), "m": (1092, 510, 0.68, 0.6), "l": (1092, 1146, 0.62, 0.58)}

def imageset(base, name, png_bytes, template=False):
    d = os.path.join(base, name + ".imageset"); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, name + ".png"), "wb").write(png_bytes)
    meta = {"images": [{"filename": name + ".png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}
    if template: meta["properties"] = {"template-rendering-intent": "template"}
    json.dump(meta, open(os.path.join(d, "Contents.json"), "w"), indent=1)

async def main():
    port = 8791
    h = functools.partial(http.server.SimpleHTTPRequestHandler, directory=WEB)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", port), h); threading.Thread(target=srv.serve_forever, daemon=True).start()
    os.makedirs(WA, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(WA, "Contents.json"), "w"))
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={"width": 1200, "height": 1200})
        async def shot(q, w, hh, transparent=False):
            await pg.set_viewport_size({"width": w, "height": hh})
            await pg.goto(f"http://127.0.0.1:{port}/index.html?mode=still&w={w}&h={hh}&{q}")
            await pg.wait_for_function("document.title=='ok'", timeout=30000)
            return await pg.locator("#cv").screenshot(omit_background=transparent)
        for pose in POSES:
            for sz, (w, hh, cx, ch) in SIZES.items():
                for th in ("dark", "light"):
                    imageset(WA, f"w_{sz}_{pose}_{th[0]}", await shot(f"pose={pose}&theme={th}&cx={cx}&ch={ch}", w, hh))
            imageset(WA, f"mask_{pose}", await shot(f"pose={pose}&kind=mask&cx=0.62&ch=0.78", 480, 216, True))
            imageset(WA, f"maskc_{pose}", await shot(f"pose={pose}&kind=maskc&cx=0.5&ch=0.55", 216, 216, True))
            print("pose", pose, flush=True)
        icon = await shot("pose=sit&theme=dark&kind=icon&cx=0.6&ch=0.5", 1024, 1024)
        d = os.path.join(AA, "AppIcon.appiconset"); os.makedirs(d, exist_ok=True); open(os.path.join(d, "icon.png"), "wb").write(icon)
        json.dump({"images": [{"filename": "icon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=1)
        os.makedirs(os.path.join(ROOT, "assets"), exist_ok=True); open(os.path.join(ROOT, "assets", "icon.png"), "wb").write(icon)
        await b.close()
    srv.shutdown()
asyncio.run(main())
