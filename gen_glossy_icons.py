import os, math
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
    # إنشاء خلفية متدرجة أخضر زمردي لامع وذهبي لامع تملأ كامل المربع
    base = Image.new("RGBA", (px, px), (5, 25, 16, 255))
    draw = ImageDraw.Draw(base)

    for y in range(px):
        t = y / max(1, px - 1)
        if mode == "gold_emerald":
            # تدرج ذهبي لامع إلى أخضر زمردي غني
            r = int(212 * (1 - t) + 6 * t)
            g = int(170 * (1 - t) + 92 * t)
            b = int(38 * (1 - t) + 46 * t)
        else:
            # تدرج أخضر زمردي لامع إلى ذهبي دافئ في الأسفل
            r = int(8 * (1 - t) + 185 * t)
            g = int(138 * (1 - t) + 145 * t)
            b = int(66 * (1 - t) + 32 * t)
        draw.line([(0, y), (px, y)], fill=(r, g, b, 255))

    # إضافة لمعان وبريق على الزوايا والأطراف
    glow = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    r1 = max(8, int(px * 0.42))
    # بريق ذهبي لامع في الزاوية العلوية اليمنى والعلوية اليسرى
    gdraw.ellipse([-r1 // 2, -r1 // 2, r1, r1], fill=(255, 223, 95, 130))
    gdraw.ellipse([px - r1, -r1 // 2, px + r1 // 2, r1], fill=(45, 235, 115, 120))
    # بريق أخضر/ذهبي لامع في الزوايا السفلية
    gdraw.ellipse([-r1 // 2, px - r1, r1, px + r1 // 2], fill=(255, 210, 65, 115))
    gdraw.ellipse([px - r1, px - r1, px + r1 // 2, px + r1 // 2], fill=(20, 195, 95, 130))

    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(3, px // 10)))
    combined = Image.alpha_composite(base, glow)
    return combined

def build_full_bleed_icon(src_path, px, mode):
    bg = make_glossy_emerald_gold_bg(px, mode=mode)
    im = Image.open(src_path).convert("RGBA")

    # ملء الإطار بالكامل تقريباً (94%) مع الحفاظ على التوازن وتقليل قص الحواف قدر الإمكان
    target_box = int(px * 0.94)
    # إذا كانت الصورة مرتفعة جداً نستخدم fit/cover متوازن ثم ندمج مع الخلفية اللامعة
    filled = ImageOps.fit(im, (target_box, target_box), method=Image.Resampling.LANCZOS, centering=(0.5, 0.42))

    # إضافة إطار خفيف لامع حول الصورة لتندمج بسلاسة مع الزوايا اللامعة
    frame_draw = ImageDraw.Draw(bg)
    border_w = max(1, px // 48)
    frame_draw.rectangle(
        [border_w, border_w, px - border_w - 1, px - border_w - 1],
        outline=(255, 215, 64, 210),
        width=border_w
    )

    offset = (px - target_box) // 2
    bg.paste(filled, (offset, offset), filled)
    return bg

for proj, src, mode in [
    ("android-soft", soft_src, "emerald_gold"),
    ("android-generator", gen_src, "gold_emerald"),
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
        icon = build_full_bleed_icon(src, px, mode=mode)
        for fn in ["ic_launcher.png", "ic_launcher_round.png", "ic_launcher_foreground.png"]:
            icon.save(os.path.join(d, fn), format="PNG")

    print(f"تم توليد أيقونات تملأ الخلفية بلمعة ذهبي/أخضر لـ {proj} من: {src}")
