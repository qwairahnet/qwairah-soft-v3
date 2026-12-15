#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$HOME/repo_build"
EXTRACTED_DIR="$HOME/qwairah-work/extracted/QwairahSoft_project"
BACKUP_DIR="$HOME/qwairah-work/backup_full_$(date +%Y%m%d_%H%M%S)"

cd "$REPO_DIR"
echo "=== 1. أخذ نسخة احتياطية كاملة ==="
mkdir -p "$BACKUP_DIR"
rsync -a --exclude='node_modules' --exclude='.git' "$REPO_DIR/" "$BACKUP_DIR/"

if [ -d "$EXTRACTED_DIR" ]; then
  echo "=== 2. دمج جميع ملفات الأرشيف المستخرج ==="
  rsync -a --exclude='node_modules' --exclude='.git' "$EXTRACTED_DIR/" "$REPO_DIR/"
fi

echo "=== 3. تشغيل البناء الأساسي build.mjs ==="
node build.mjs

mkdir -p www apps/soft/www apps/generator/www dist

# نسخ ملفات الويب الأساسية لنسخة قويره سوفت
cp -f www/index.html apps/soft/www/index.html
cp -f www/index.html dist/QwairahSoft_index.html

# تحديد مصدر مولد قويره سوفت
GEN_SRC=""
if [ -f "tools/activation_generator.html" ]; then
  GEN_SRC="tools/activation_generator.html"
elif [ -f "QwairahSoft_actvation_panel.html" ]; then
  GEN_SRC="QwairahSoft_actvation_panel.html"
fi

if [ -n "$GEN_SRC" ]; then
  cp -f "$GEN_SRC" apps/generator/www/index.html
fi

echo "=== 4. نسخ جميع الصور والفيديو إلى مجلدات البناء ==="
for target_dir in "www" "apps/soft/www" "apps/generator/www" "dist"; do
  [ -f "www/QWAIRAH_SOFT.png" ] && [ "$target_dir" != "www" ] && cp -f "www/QWAIRAH_SOFT.png" "$target_dir/QWAIRAH_SOFT.png"
  [ -f "Generator_Qwairah_soft.png" ] && cp -f "Generator_Qwairah_soft.png" "$target_dir/Generator_Qwairah_soft.png"
  [ -f "src/logo.webp" ] && cp -f "src/logo.webp" "$target_dir/logo.webp"
  [ -f "QwairahSoft_turorail.mp4" ] && cp -f "QwairahSoft_turorail.mp4" "$target_dir/QwairahSoft_turorail.mp4"
done

echo "=== 5. ربط الفيديو والصور داخل نسختي (قويره سوفت) و (مولد قويره سوفت) ==="
node -e '
const fs = require("fs");

function injectMediaBlock(htmlPath, opts) {
  if (!fs.existsSync(htmlPath)) return;
  let html = fs.readFileSync(htmlPath, "utf8");
  if (html.includes("id=\"qw-media-showcase\"")) return;

  const items = [];
  if (opts.img && fs.existsSync(opts.img)) {
    items.push(
      `<div style="margin:6px"><img src="${opts.img}" alt="${opts.img}" style="max-width:240px;width:100%;border-radius:10px;border:1px solid #d4af37;display:block;margin:auto"></div>`
    );
  }
  if (opts.secondaryImg && fs.existsSync(opts.secondaryImg)) {
    items.push(
      `<div style="margin:6px"><img src="${opts.secondaryImg}" alt="${opts.secondaryImg}" style="max-width:200px;width:100%;border-radius:10px;border:1px solid #0d6e3f;display:block;margin:auto"></div>`
    );
  }
  if (opts.video && fs.existsSync(opts.video)) {
    items.push(
      `<div style="margin:8px auto;max-width:420px"><video controls playsinline preload="metadata" poster="${opts.img || ""}" style="width:100%;border-radius:12px;border:1px solid #d4af37;background:#000"><source src="${opts.video}" type="video/mp4">المتصفح لا يدعم تشغيل الفيديو</video></div>`
    );
  }

  if (!items.length) return;

  const block = `
<div id="qw-media-showcase" dir="rtl" style="margin:12px auto;padding:12px;max-width:680px;background:#071b13;color:#f5f7f6;border:1px solid rgba(212,175,55,0.45);border-radius:14px;text-align:center;font-family:Tajawal,Cairo,sans-serif">
  <div style="font-weight:700;color:#ffd700;margin-bottom:8px">${opts.title}</div>
  <div style="display:flex;flex-wrap:wrap;justify-content:center;align-items:center;gap:10px">
    ${items.join("\n    ")}
  </div>
</div>`;

  if (/<body[^>]*>/i.test(html)) {
    html = html.replace(/<body([^>]*)>/i, "<body$1>\n" + block);
  } else {
    html = block + "\n" + html;
  }
  fs.writeFileSync(htmlPath, html, "utf8");
  console.log("تم ربط الوسائط في:", htmlPath);
}

injectMediaBlock("apps/soft/www/index.html", {
  title: "قويره سوفت — الوسائط والشرح المرئي",
  img: "QWAIRAH_SOFT.png",
  secondaryImg: "Generator_Qwairah_soft.png",
  video: "QwairahSoft_turorail.mp4"
});

injectMediaBlock("www/index.html", {
  title: "قويره سوفت — الوسائط والشرح المرئي",
  img: "QWAIRAH_SOFT.png",
  secondaryImg: "Generator_Qwairah_soft.png",
  video: "QwairahSoft_turorail.mp4"
});

injectMediaBlock("apps/generator/www/index.html", {
  title: "مولد قويره سوفت — الهوية والشرح المرئي",
  img: "Generator_Qwairah_soft.png",
  secondaryImg: "QWAIRAH_SOFT.png",
  video: "QwairahSoft_turorail.mp4"
});
'

echo "=== 6. التحقق من وجود جميع الملفات في مجلدات البناء ==="
for f in \
  "apps/soft/www/index.html" \
  "apps/soft/www/QWAIRAH_SOFT.png" \
  "apps/soft/www/Generator_Qwairah_soft.png" \
  "apps/soft/www/QwairahSoft_turorail.mp4" \
  "apps/generator/www/index.html" \
  "apps/generator/www/Generator_Qwairah_soft.png" \
  "apps/generator/www/QWAIRAH_SOFT.png" \
  "apps/generator/www/QwairahSoft_turorail.mp4"
do
  if [ -f "$f" ]; then
    ls -lh "$f"
  else
    echo "تنبيه: الملف غير موجود -> $f"
  fi
done

echo "=== 7. رفع جميع التغييرات إلى المستودع ==="
git add -A
git commit -m "Include video, images, and project files in soft and generator builds" || echo "لا توجد تغييرات جديدة للـ commit"
git push -f origin main
echo "اكتمل بناء جميع الملفات والوسائط ورفعها بنجاح!"
