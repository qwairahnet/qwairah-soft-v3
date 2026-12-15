#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

if [ ! -d "$HOME/storage/shared" ] && [ ! -d "/sdcard" ]; then
  echo "جاري تفعيل صلاحية التخزين في Termux..."
  termux-setup-storage || true
fi

DEST_DL="/sdcard/Download"
if [ ! -d "$DEST_DL" ] && [ -d "$HOME/storage/downloads" ]; then
  DEST_DL="$HOME/storage/downloads"
fi
mkdir -p "$DEST_DL"

RUN_ID="$(gh run list --limit 5 --json databaseId,conclusion --jq '[.[] | select(.conclusion=="success")][0].databaseId // empty')"
mkdir -p downloaded_apks
if [ -n "$RUN_ID" ]; then
  gh run download "$RUN_ID" -n qwairah-apks -D downloaded_apks --clobber 2>/dev/null || true
fi

STAGE_DIR="$HOME/repo_build/_build_bundle_stage"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"

copy_if_exists() {
  local src="$1"
  local rel="$2"
  if [ -e "$src" ]; then
    mkdir -p "$STAGE_DIR/$(dirname "$rel")"
    cp -rf "$src" "$STAGE_DIR/$rel"
  fi
}

copy_if_exists "downloaded_apks/QwairahSoft-debug.apk" "apks/QwairahSoft-debug.apk"
copy_if_exists "downloaded_apks/QwairahGenerator-debug.apk" "apks/QwairahGenerator-debug.apk"

copy_if_exists ".github/workflows/build-apks.yml" "workflow/build-apks.yml"
copy_if_exists "gen_glossy_icons.py" "scripts/gen_glossy_icons.py"
copy_if_exists "make_safe_icons.py" "scripts/make_safe_icons.py"

copy_if_exists "www/index.html" "web/www_index.html"
copy_if_exists "tools/activation_generator.html" "web/activation_generator.html"
copy_if_exists "QwairahSoft_actvation_panel.html" "web/QwairahSoft_actvation_panel.html"
copy_if_exists "apps/soft/www" "web/apps_soft_www"
copy_if_exists "apps/generator/www" "web/apps_generator_www"

for f in QWAIRAH_SOFT.png Generator_Qwairah_soft.png logo.webp QwairahSoft_turorail.mp4; do
  copy_if_exists "$f" "media/root_$f"
  copy_if_exists "www/$f" "media/www_$f"
done

for proj in android-soft android-generator; do
  copy_if_exists "$proj/app/src/main/res" "$proj/res"
  copy_if_exists "$proj/app/src/main/assets/public" "$proj/assets_public"
  copy_if_exists "$proj/capacitor-cordova-android-plugins/build.gradle" "$proj/plugins/build.gradle"
  copy_if_exists "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle" "$proj/plugins/cordova.variables.gradle"
done

STAMP="$(date +%Y%m%d_%H%M%S)"
ZIP_NAME="qwairah_build_files_${STAMP}.zip"
ZIP_PATH="$DEST_DL/$ZIP_NAME"

python3 - "$STAGE_DIR" "$ZIP_PATH" << 'PY_ZIP'
import os, sys, zipfile

src_dir, zip_path = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for root, _, files in os.walk(src_dir):
        for fn in files:
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, src_dir)
            zf.write(full, arcname=rel)

print("ZIP_CREATED:", zip_path, "SIZE_BYTES:", os.path.getsize(zip_path))
PY_ZIP

rm -rf "$STAGE_DIR"
ls -lh "$ZIP_PATH"
echo "تم إرسال الملف المضغوط بنجاح إلى: $ZIP_PATH"
