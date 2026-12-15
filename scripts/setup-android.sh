#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

echo "=========================================="
echo " Qwairah Soft - Android Setup & Assets"
echo "=========================================="

WWW_DIR="$ROOT_DIR/www"
ANDROID_APP="$ROOT_DIR/android/app"
ANDROID_MAIN="$ANDROID_APP/src/main"
ANDROID_ASSETS_PUBLIC="$ANDROID_MAIN/assets/public"
ANDROID_RES_RAW="$ANDROID_MAIN/res/raw"
ANDROID_RES_MIPMAP="$ANDROID_MAIN/res"

mkdir -p "$WWW_DIR"

copy_dir_recursive() {
  local src="$1"
  local dst="$2"
  [ -d "$src" ] || return 0
  mkdir -p "$dst"
  cp -a "$src/." "$dst/"
}

# 1. نسخ الملفات الجذرية والوسائط وملفات QwairahSoft_* إلى www/
for f in \
  QwairahSoft_index.html \
  QwairahSoft_actvation_panel.html \
  QWAIRAH_SOFT.png \
  Generator_Qwairah_soft.png \
  QwairahSoft_turorail.mp4 \
  capacitor.config.json \
  README_AR.md \
  qwairah_termux.sh
do
  if [ -f "$ROOT_DIR/$f" ]; then
    cp -f "$ROOT_DIR/$f" "$WWW_DIR/$f"
    echo "Copied root file -> www/$f"
  fi
done

# نسخ بقية الصور ومقاطع الفيديو وملفات QwairahSoft_* في الجذر أو المجلدات الفرعية
while IFS= read -r -d '' file; do
  rel="${file#$ROOT_DIR/}"
  case "$rel" in
    .git/*|node_modules/*|android/*|www/*|.github/*) continue ;;
  esac
  mkdir -p "$WWW_DIR/$(dirname "$rel")"
  cp -f "$file" "$WWW_DIR/$rel"
done < <(find "$ROOT_DIR" -maxdepth 3 -type f \( \
  -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \
  -o -iname "*.gif" -o -iname "*.svg" -o -iname "*.mp4" -o -iname "*.webm" \
  -o -iname "*.mp3" -o -iname "*.wav" -o -iname "*.ogg" -o -iname "*.json" \
  -o -name "QwairahSoft_*" \
\) -print0)

# نسخ مجلدات إضافية إن وُجدت
for d in assets media tutorials data templates tools; do
  if [ -d "$ROOT_DIR/$d" ]; then
    copy_dir_recursive "$ROOT_DIR/$d" "$WWW_DIR/$d"
    echo "Copied directory -> www/$d"
  fi
done

# التأكد من وجود index.html داخل www/
if [ ! -f "$WWW_DIR/index.html" ]; then
  if [ -f "$ROOT_DIR/QwairahSoft_index.html" ]; then
    cp -f "$ROOT_DIR/QwairahSoft_index.html" "$WWW_DIR/index.html"
  elif [ -f "$ROOT_DIR/dist/index.html" ]; then
    cp -f "$ROOT_DIR/dist/index.html" "$WWW_DIR/index.html"
  fi
fi

# 2. تطبيق android-overrides أو android-soft إن وُجدت
if [ -d "$ROOT_DIR/android-overrides" ] && [ -d "$ANDROID_APP" ]; then
  echo "Applying android-overrides..."
  cp -a "$ROOT_DIR/android-overrides/." "$ANDROID_APP/"
fi

if [ -d "$ROOT_DIR/android-soft" ] && [ -d "$ANDROID_APP" ]; then
  echo "Merging android-soft..."
  cp -a "$ROOT_DIR/android-soft/." "$ANDROID_APP/"
fi

# 3. تسجيل QwairahAndroidPlugin تلقائياً في MainActivity.java
register_plugin_in_main_activity() {
  local java_root="$ANDROID_MAIN/java"
  [ -d "$java_root" ] || return 0

  local main_java=""
  main_java="$(find "$java_root" -name "MainActivity.java" -print -quit 2>/dev/null || true)"

  if [ -z "$main_java" ]; then
    local pkg_dir="$java_root/com/qwairahsoft/app"
    mkdir -p "$pkg_dir"
    main_java="$pkg_dir/MainActivity.java"
    cat << 'JAVA_EOF' > "$main_java"
package com.qwairahsoft.app;

import android.os.Bundle;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(QwairahAndroidPlugin.class);
        super.onCreate(savedInstanceState);
    }
}
JAVA_EOF
    echo "Created MainActivity.java and registered QwairahAndroidPlugin."
    return 0
  fi

  # استخراج حزمة MainActivity.java إن لم تكن com.qwairahsoft.app
  local main_pkg
  main_pkg="$(sed -n 's/^package \+\([a-zA-Z0-9_.]\+\);.*/\1/p' "$main_java" | head -n 1)"
  if [ -n "$main_pkg" ] && [ "$main_pkg" != "com.qwairahsoft.app" ]; then
    local plugin_src="$java_root/com/qwairahsoft/app/QwairahAndroidPlugin.java"
    local target_plugin="$java_root/$(echo "$main_pkg" | tr '.' '/')/QwairahAndroidPlugin.java"
    if [ -f "$plugin_src" ] && [ ! -f "$target_plugin" ]; then
      mkdir -p "$(dirname "$target_plugin")"
      sed "s/^package com\.qwairahsoft\.app;/package $main_pkg;/" "$plugin_src" > "$target_plugin"
      echo "Copied QwairahAndroidPlugin to package $main_pkg"
    fi
  fi

  if grep -q "QwairahAndroidPlugin" "$main_java"; then
    echo "QwairahAndroidPlugin is already registered in $main_java"
    return 0
  fi

  node -e '
const fs = require("fs");
const file = process.argv[1];
let src = fs.readFileSync(file, "utf8");

if (!/import\s+com\.getcapacitor\.BridgeActivity\s*;/.test(src)) {
  src = src.replace(/^(package\s+[^;]+;\s*)/m, "$1\nimport com.getcapacitor.BridgeActivity;\n");
}

if (/super\.onCreate\s*\(\s*savedInstanceState\s*\)\s*;/.test(src)) {
  src = src.replace(
    /super\.onCreate\s*\(\s*savedInstanceState\s*\)\s*;/,
    "registerPlugin(QwairahAndroidPlugin.class);\n        super.onCreate(savedInstanceState);"
  );
} else if (/onCreate\s*\(\s*Bundle\s+savedInstanceState\s*\)\s*\{/.test(src)) {
  src = src.replace(
    /(onCreate\s*\(\s*Bundle\s+savedInstanceState\s*\)\s*\{)/,
    "$1\n        registerPlugin(QwairahAndroidPlugin.class);"
  );
}

fs.writeFileSync(file, src, "utf8");
' "$main_java"
  echo "Registered QwairahAndroidPlugin in $main_java"
}

if [ -d "$ANDROID_MAIN" ]; then
  register_plugin_in_main_activity
fi

# 4. نسخ الأصول والوسائط إلى مجلدات Android assets و res/raw
if [ -d "$ANDROID_MAIN" ]; then
  mkdir -p "$ANDROID_ASSETS_PUBLIC" "$ANDROID_RES_RAW"
  cp -a "$WWW_DIR/." "$ANDROID_ASSETS_PUBLIC/"
  echo "Synced assets to $ANDROID_ASSETS_PUBLIC"

  for media_file in \
    "$ROOT_DIR/QwairahSoft_turorail.mp4" \
    "$ROOT_DIR/QWAIRAH_SOFT.png" \
    "$ROOT_DIR/Generator_Qwairah_soft.png"
  do
    if [ -f "$media_file" ]; then
      base_name="$(basename "$media_file")"
      raw_name="$(echo "${base_name%.*}" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_]/_/g').${base_name##*.}"
      cp -f "$media_file" "$ANDROID_RES_RAW/$raw_name"
      echo "Copied raw resource -> res/raw/$raw_name"
    fi
  done
fi

# 5. توليد أيقونات التطبيق من الشعار
ICON_SOURCE=""
if [ -f "$ROOT_DIR/QWAIRAH_SOFT.png" ]; then
  ICON_SOURCE="$ROOT_DIR/QWAIRAH_SOFT.png"
elif [ -f "$ROOT_DIR/Generator_Qwairah_soft.png" ]; then
  ICON_SOURCE="$ROOT_DIR/Generator_Qwairah_soft.png"
elif [ -f "$ROOT_DIR/src/logo.webp" ]; then
  ICON_SOURCE="$ROOT_DIR/src/logo.webp"
fi

if [ -n "$ICON_SOURCE" ] && [ -d "$ANDROID_RES_MIPMAP" ]; then
  echo "Generating app icons from: $ICON_SOURCE"
  if command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1; then
    IM_CMD="magick"
    command -v magick >/dev/null 2>&1 || IM_CMD="convert"

    declare -A DENSITIES=(
      ["mipmap-mdpi"]="48"
      ["mipmap-hdpi"]="72"
      ["mipmap-xhdpi"]="96"
      ["mipmap-xxhdpi"]="144"
      ["mipmap-xxxhdpi"]="192"
    )

    for folder in "${!DENSITIES[@]}"; do
      size="${DENSITIES[$folder]}"
      target_dir="$ANDROID_RES_MIPMAP/$folder"
      mkdir -p "$target_dir"
      $IM_CMD "$ICON_SOURCE" -resize "${size}x${size}!" "$target_dir/ic_launcher.png" || true
      $IM_CMD "$ICON_SOURCE" -resize "${size}x${size}!" "$target_dir/ic_launcher_round.png" || true
      $IM_CMD "$ICON_SOURCE" -resize "${size}x${size}!" "$target_dir/ic_launcher_foreground.png" || true
    done
    echo "Updated mipmap launcher icons."
  else
    echo "ImageMagick not found; copying source icon to mipmap folders as fallback."
    for folder in mipmap-mdpi mipmap-hdpi mipmap-xhdpi mipmap-xxhdpi mipmap-xxxhdpi; do
      mkdir -p "$ANDROID_RES_MIPMAP/$folder"
      cp -f "$ICON_SOURCE" "$ANDROID_RES_MIPMAP/$folder/ic_launcher.png"
      cp -f "$ICON_SOURCE" "$ANDROID_RES_MIPMAP/$folder/ic_launcher_round.png"
    done
  fi
fi

# 6. ضبط صلاحيات الملفات والسكربتات
chmod +x "$ROOT_DIR/scripts/"*.sh "$ROOT_DIR/"*.sh 2>/dev/null || true
if [ -f "$ROOT_DIR/android/gradlew" ]; then
  chmod +x "$ROOT_DIR/android/gradlew"
fi
chmod -R u+rwX "$WWW_DIR" "$ROOT_DIR/scripts" "$ROOT_DIR/tools" 2>/dev/null || true
if [ -d "$ROOT_DIR/android" ]; then
  chmod -R u+rwX "$ROOT_DIR/android" 2>/dev/null || true
fi

echo "=========================================="
echo " setup-android.sh completed successfully!"
echo "=========================================="
