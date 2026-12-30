import json
import os
import shutil

os.makedirs("game/assets/characters", exist_ok=True)
os.makedirs("game/assets/monsters", exist_ok=True)
os.makedirs("game/assets/backgrounds", exist_ok=True)
os.makedirs("game/assets/music", exist_ok=True)
os.makedirs("game/shaders_ref", exist_ok=True)

def find_files(root, exts, include_terms=None, limit=3):
    found = []
    if not os.path.isdir(root):
        return found
    for dp, _, fns in os.walk(root):
        lp = dp.lower()
        for fn in sorted(fns):
            lf = fn.lower()
            if not any(lf.endswith(e) for e in exts):
                continue
            if include_terms and not any(t in lp or t in lf for t in include_terms):
                continue
            found.append(os.path.join(dp, fn))
            if len(found) >= limit:
                return found
    return found

def copy_group(src_list, dst_dir, res_prefix):
    out = []
    for i, src in enumerate(src_list):
        ext = os.path.splitext(src)[1].lower()
        name = f"item_{i}{ext}"
        shutil.copy2(src, os.path.join(dst_dir, name))
        out.append(f"{res_prefix}/{name}")
    return out

chars = find_files("ninja_src", [".png"], ["character", "hero", "ninja", "actor"], limit=3)
mons = find_files("ninja_src", [".png"], ["monster", "boss", "slime", "enemy"], limit=3)
bgs = find_files("ninja_src", [".png"], ["background", "tileset", "world", "scene"], limit=2)
mus = find_files("ninja_src", [".ogg", ".wav", ".mp3"], ["music", "theme", "song", "bgm"], limit=2)
shaders = find_files("shaders_src", [".gdshader", ".shader"], ["2d", "glow", "shockwave", "water"], limit=5)

for i, sp in enumerate(shaders):
    shutil.copy2(sp, os.path.join("game/shaders_ref", os.path.basename(sp)))

manifest = {
    "characters": copy_group(chars, "game/assets/characters", "res://assets/characters"),
    "monsters": copy_group(mons, "game/assets/monsters", "res://assets/monsters"),
    "backgrounds": copy_group(bgs, "game/assets/backgrounds", "res://assets/backgrounds"),
    "music": copy_group(mus, "game/assets/music", "res://assets/music"),
    "reference_shaders": [os.path.basename(p) for p in shaders],
}

with open("game/assets_manifest.json", "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2)

print("Prepared assets_manifest.json:")
print(json.dumps(manifest, indent=2))
