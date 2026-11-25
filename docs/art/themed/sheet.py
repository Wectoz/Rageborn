#!/usr/bin/env python3
"""Review sheet of themed art on the in-game mock-up: one row per folder, four cells
(modern sides, modern above, legacy sides, legacy above).
usage: sheet.py OUT.png "Row label=folder:key" ...   (folders relative to this directory)"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCENE = ('<div style="width:400px;height:330px;background:linear-gradient(#6f8f5a,#4d6b3f 55%,#7a6a4a);position:relative;overflow:hidden">'
         '<div style="position:absolute;left:175px;top:120px;width:50px;height:120px;background:#2b2b33;border-radius:22px 22px 8px 8px"></div>'
         '<div style="position:absolute;left:182px;top:92px;width:36px;height:36px;background:#2b2b33;border-radius:50%"></div>{art}</div>')
SIDE = ('<img src="{f}" style="position:absolute;left:50px;top:75px;width:120px;height:180px;mix-blend-mode:screen">'
        '<img src="{f}" style="position:absolute;left:230px;top:75px;width:120px;height:180px;mix-blend-mode:screen;transform:scaleX(-1)">')
TOP = '<img src="{f}" style="position:absolute;left:80px;top:-20px;width:240px;height:160px;mix-blend-mode:screen">'

out, rows = sys.argv[1], sys.argv[2:]
html = ['<body style="margin:0;background:#15151c;font:14px sans-serif;color:#ddd">']
for row in rows:
    label, where = row.split("=", 1)
    folder, key = where.split(":")
    icon = f"{folder}/icon.jpg"
    head = f'<img src="{icon}" style="height:28px;vertical-align:middle;margin-right:8px">' if os.path.exists(os.path.join(HERE, icon)) else ""
    html.append(f'<h2 style="margin:14px 20px 0">{head}{label}</h2><div style="display:flex;gap:22px;padding:10px 20px">')
    for era in ("modern", "legacy"):
        for kind, tpl, name in (("side1", SIDE, "sides"), ("top1", TOP, "above")):
            f = f"{folder}/{key}_{era}_{kind}.png"
            art = tpl.format(f=f) if os.path.exists(os.path.join(HERE, f)) else ""
            html.append(f'<div style="text-align:center">{SCENE.format(art=art)}<div style="margin-top:6px">{era} {name}{"" if art else " (missing)"}</div></div>')
    html.append("</div>")
page = os.path.join(HERE, ".sheet.html")
open(page, "w").write("".join(html) + "</body>")
subprocess.run(["google-chrome", "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
                "--allow-file-access-from-files", f"--window-size=1730,{len(rows) * 418 + 10}",
                f"--screenshot={os.path.abspath(out)}", "file://" + page],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
os.remove(page)
print("wrote", out)
