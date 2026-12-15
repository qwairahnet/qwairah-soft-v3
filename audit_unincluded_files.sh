#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=== 1. فحص خطوة المزامنة والأيقونات في .github/workflows/build-apks.yml ==="
if [ -f .github/workflows/build-apks.yml ]; then
  grep -nE "npm run build|apps/|assets/public|gen_glossy_icons|make_safe_icons|android-overrides|QwairahSoft_index\.html|activation_generator" .github/workflows/build-apks.yml || true
else
  echo "ملف .github/workflows/build-apks.yml غير موجود"
fi

echo ""
echo "=== 2. الملفات المتتبعة التي لا تقع ضمن المسارات المنسوخة مباشرة ==="
git ls-files | grep -vE '^(apps/(soft|generator)/www/|android-(soft|generator)/app/src/main/(res/mipmap-|assets/public/)|\.github/workflows/build-apks\.yml$|gen_glossy_icons\.py$)' | sort

echo ""
echo "=== 3. فحص MainActivity في android-soft و android-generator ==="
for f in \
  "android-soft/app/src/main/java/com/qwairah/soft/MainActivity.java" \
  "android-generator/app/src/main/java/com/qwairah/generator/MainActivity.java"; do
  if [ -f "$f" ]; then
    echo "--- $f ---"
    cat "$f"
    echo ""
  fi
done

echo ""
echo "=== 4. فحص أبعاد الصور في android-overrides و www ==="
python3 - << 'PY_IMG'
import os
from PIL import Image

imgs = [
    "android-overrides/icon-1024.png",
    "android-overrides/icon-fg-1024.png",
    "www/QWAIRAH_SOFT.png",
    "www/Generator_Qwairah_soft.png",
    "www/logo.webp",
    "src/logo.webp",
]
for p in imgs:
    if os.path.isfile(p):
        with Image.open(p) as im:
            print(f"{p:38s} | mode={im.mode:5s} | size={im.size[0]}x{im.size[1]} | bytes={os.path.getsize(p)}")
    else:
        print(f"{p:38s} | غير موجود")
PY_IMG

echo ""
echo "=== 5. فحص build.mjs و capacitor.config.json إن وُجدا ==="
for cfg in "capacitor.config.json" "build.mjs"; do
  if [ -f "$cfg" ]; then
    echo "--- $cfg (أول 45 سطراً) ---"
    head -n 45 "$cfg"
    echo ""
  fi
done
