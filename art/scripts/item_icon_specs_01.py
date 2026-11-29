"""
item_icon_specs_01.py: reads every gear item's model and colours out of src/shared/Config/ShopConfig.luau and writes
art/ui/items/item_icon_specs.json, which render_ui_icons_01.py reads for "item:<id>" pictures (the INVENTORY's item
pictures, user 2026-11-29: "Work on inventory item renders"; References/UI Study.md: "Pictures carry the screen. Big,
crisp item art (renders), not small 3D views").

Run: python -I art/scripts/item_icon_specs_01.py
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "src", "shared", "Config", "ShopConfig.luau")
OUT = os.path.join(ROOT, "art", "ui", "items", "item_icon_specs.json")

text = open(SRC, encoding="utf-8").read()

# the named colours at the top of the file: local BLACK, WHITE, STEEL = rgb(...), rgb(...), rgb(...)
named = {}
for names, values in re.findall(r"local ([A-Z_, ]+) = ((?:rgb\(\d+, \d+, \d+\)(?:, )?)+)", text):
    keys = [n.strip() for n in names.split(",")]
    rgbs = re.findall(r"rgb\((\d+), (\d+), (\d+)\)", values)
    for key, value in zip(keys, rgbs):
        named[key] = [int(v) for v in value]


def colour_of(token):
    token = token.strip()
    m = re.match(r"rgb\((\d+), (\d+), (\d+)\)", token)
    if m:
        return [int(v) for v in m.groups()]
    return named[token]


items = {}
start = text.index("ShopConfig.Items = {")
body = text[start:text.index("} :: { Item }", start)]
for block in re.findall(r"\{ id = .*?colours = \{.*?\} \}", body, flags=re.S):
    item_id = re.search(r'id = "([^"]+)"', block).group(1)
    name = re.search(r'name = "([^"]+)"', block).group(1)
    model = re.search(r'model = "([^"]+)"', block).group(1)
    category = re.search(r'category = "([^"]+)"', block).group(1)
    colours_src = re.search(r"colours = \{(.*?)\} \}", block, flags=re.S).group(1)
    colours = {}
    for key, value in re.findall(r"(\w+) = (rgb\(\d+, \d+, \d+\)|[A-Z_]+)", colours_src):
        colours[key] = colour_of(value)
    items[item_id] = {"name": name, "model": model, "category": category, "colours": colours}

os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump({"about": "Generated from ShopConfig.luau by art/scripts/item_icon_specs_01.py (sRGB 0-255).", "items": items},
          open(OUT, "w", encoding="utf-8"), indent=1)
print(len(items), "items ->", OUT)
for k, v in items.items():
    print(" ", k, v["model"], len(v["colours"]), "colours")
