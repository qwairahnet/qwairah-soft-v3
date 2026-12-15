#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

cat << 'PY_GLOSS' > gen_glossy_icons.py
import os
from PIL import Image, ImageDraw, ImageFilter, ImageOps

def find_first(candidates):
    for c in candidates:
        if os.path.isfile(c):
            return c
    return None

soft_src = find_first([
    "www/QWAIRAH_SOFT.png", "QWAIRAH_SOFT.png", "apps/soft/www/QWAIRAH_SOFT.png",
    "www/logo.webp", "logo.webp", "www/Generator_Qwairah_soft.png"
])
gen_src = find_first([
    "www/Generator_Qwairah_soft.png", "Generator_Qwairah_soft.png", "apps/generator/www/Generator_Qwairah_soft.png",
    "www/logo.webp", "logo.webp", "www/QWAIRAH_SOFT.png"
])

sizes = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

def make_glossy_emerald_gold_bg(px, mode="emerald_gold"):
    base = Image.new("RGBA", (px, px), (5, 20, 14, 255))
    draw = ImageDraw.Draw(base)

    # تدرج غني من الأخضر الزمردي اللامع إلى الذهبي اللامع
    for y in range(px):
        t = y / max(1, px - 1)
        if mode == "gold_emerald":
            r = int(218 * (1 - t) + 7 * t)
            g = int(175 * (1 - t) + 115 * t)
            b = int(42 * (1 - t) + 55 * t)
        else:
            r = int(6 * (1 - t) + 195 * t)
            g = int(155 * (1 - t) + 152 * t)
            b = int(74 * (1 - t) + 34 * t)
        draw.line([(0, y), (px, y)], fill=(r, g, b, 255))

    # لمعان ذهبي وأخضر على الجانبين الأيمن والأيسر والزوايا
    glow = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    r1 = max(10, int(px * 0.45))

    # جانب أيسر وأيمن بلمعة ذهبية وخضراء
    gdraw.ellipse([-r1 // 2, int(px * 0.12), r1, int(px * 0.88)], fill=(255, 218, 75, 135))
    gdraw.ellipse([px - r1, int(px * 0.12), px + r1 // 2, int(px * 0.88)], fill=(35, 220, 105, 135))

    # بريق الزوايا الأربع
    gdraw.ellipse([-r1 // 2, -r1 // 2, r1, r1], fill=(255, 226, 95, 140))
    gdraw.ellipse([px - r1, -r1 // 2, px + r1 // 2, r1], fill=(60, 240, 125, 130))
    gdraw.ellipse([-r1 // 2, px - r1, r1, px + r1 // 2], fill=(255, 212, 64, 130))
    gdraw.ellipse([px - r1, px - r1, px + r1 // 2, px + r1 // 2], fill=(25, 205, 100, 140))

    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(3, px // 9)))
    return Image.alpha_composite(base, glow)

def build_soft_full_contain_icon(src_path, px):
    bg = make_glossy_emerald_gold_bg(px, mode="emerald_gold")
    im = Image.open(src_path).convert("RGBA")

    # إزالة السواد الخالص القريب من الحواف لجعل الشعار يندمج مع الخلفية اللامعة
    px_data = im.getdata()
    cleaned = []
    for r, g, b, a in px_data:
        if r < 14 and g < 14 and b < 14:
            cleaned.append((r, g, b, 0))
        else:
            cleaned.append((r, g, b, a))
    im.putdata(cleaned)

    # احتواء كامل (contain) بنسبة 84% ليظهر الشعار كاملاً دون أي قص
    target_box = int(px * 0.84)
    fitted = ImageOps.contain(im, (target_box, target_box), method=Image.Resampling.LANCZOS)

    ox = (px - fitted.width) // 2
    oy = (px - fitted.height) // 2
    bg.paste(fitted, (ox, oy), fitted)

    # إطار ذهبي لامع خفيف حول الإطار الكامل
    draw = ImageDraw.Draw(bg)
    bw = max(1, px // 48)
    draw.rectangle([bw, bw, px - bw - 1, px - bw - 1], outline=(255, 215, 64, 220), width=bw)
    return bg

def build_gen_icon(src_path, px):
    bg = make_glossy_emerald_gold_bg(px, mode="gold_emerald")
    im = Image.open(src_path).convert("RGBA")
    target_box = int(px * 0.94)
    filled = ImageOps.fit(im, (target_box, target_box), method=Image.Resampling.LANCZOS, centering=(0.5, 0.45))
    offset = (px - target_box) // 2
    bg.paste(filled, (offset, offset), filled)
    return bg

for proj, src, kind in [
    ("android-soft", soft_src, "soft"),
    ("android-generator", gen_src, "gen"),
]:
    res_root = os.path.join(proj, "app", "src", "main", "res")
    if not os.path.isdir(res_root) or not src:
        continue

    for root, _, files in os.walk(res_root):
        for fn in files:
            if fn.startswith("ic_launcher") and not fn.endswith(".png"):
                try:
                    os.remove(os.path.join(root, fn))
                except OSError:
                    pass

    for folder, px in sizes.items():
        d = os.path.join(res_root, folder)
        os.makedirs(d, exist_ok=True)
        icon = build_soft_full_contain_icon(src, px) if kind == "soft" else build_gen_icon(src, px)
        for fn in ["ic_launcher.png", "ic_launcher_round.png", "ic_launcher_foreground.png"]:
            icon.save(os.path.join(d, fn), format="PNG")

    print(f"تم توليد أيقونة {proj} بنجاح من: {src}")
PY_GLOSS

python3 -m pip install --no-cache-dir Pillow 2>/dev/null || true
python3 gen_glossy_icons.py

git add -A
git commit -m "Full uncropped Qwairah Soft icon with glossy emerald & gold sides" || true
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo "مراقبة البناء للـ commit ${HEAD_SHA:0:7} حتى الاكتمال..."
sleep 8

while true; do
  RUN_INFO="$(gh run list --limit 4 --json databaseId,status,conclusion,headSha | node -e '
    const d = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const m = d.find(x => x.headSha === process.argv[1]);
    if (!m) process.exit(2);
    console.log(`${m.databaseId}|${m.status}|${m.conclusion || "running"}`);
  ' "$HEAD_SHA" 2>/dev/null || echo "WAIT")"

  if [ "$RUN_INFO" = "WAIT" ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء التشغيل..."
    sleep 6
    continue
  fi

  IFS='|' read -r RID ST CN <<< "$RUN_INFO"
  echo "[$(date +%H:%M:%S)] Run ID: $RID | status: $ST | conclusion: $CN"

  if [ "$ST" = "completed" ]; then
    echo "النتيجة النهائية: $CN"
    if [ "$CN" != "success" ]; then
      gh run view "$RID" --log-failed 2>/dev/null | tail -n 60 || gh run view "$RID" --log 2>/dev/null | tail -n 60 || true
    else
      echo "تم بناء قويره سوفت ومولد قويره سوفت بنجاح!"
    fi
    break
  fi
  sleep 15
done
