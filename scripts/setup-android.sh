#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

echo "=================================================="
echo " Qwairah Soft - Full Android Setup & Assets Sync"
echo "=================================================="

WWW_DIR="$ROOT_DIR/www"
ANDROID_APP="$ROOT_DIR/android/app"
ANDROID_MAIN="$ANDROID_APP/src/main"
ANDROID_ASSETS_PUBLIC="$ANDROID_MAIN/assets/public"
ANDROID_RES_RAW="$ANDROID_MAIN/res/raw"
ANDROID_RES="$ANDROID_MAIN/res"

mkdir -p "$WWW_DIR"

copy_dir_recursive() {
  local src="$1"
  local dst="$2"
  [ -d "$src" ] || return 0
  mkdir -p "$dst"
  cp -a "$src/." "$dst/"
}

# 1. نسخ جميع ملفات المستودع (صور، فيديو، صوت، HTML، JSON، سكربتات، مجلدات) إلى www/
while IFS= read -r -d '' file; do
  rel="${file#$ROOT_DIR/}"
  case "$rel" in
    .git/*|node_modules/*|android/*|www/*|.github/*) continue ;;
  esac
  mkdir -p "$WWW_DIR/$(dirname "$rel")"
  cp -f "$file" "$WWW_DIR/$rel"
done < <(find "$ROOT_DIR" -maxdepth 4 -type f -print0)

# ضمان وجود index.html داخل www/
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
    echo "Created MainActivity.java with QwairahAndroidPlugin registered."
    return 0
  fi

  local main_pkg
  main_pkg="$(sed -n 's/^package \+\([a-zA-Z0-9_.]\+\);.*/\1/p' "$main_java" | head -n 1)"
  if [ -n "$main_pkg" ] && [ "$main_pkg" != "com.qwairahsoft.app" ]; then
    local plugin_src="$java_root/com/qwairahsoft/app/QwairahAndroidPlugin.java"
    local target_plugin="$java_root/$(echo "$main_pkg" | tr '.' '/')/QwairahAndroidPlugin.java"
    if [ -f "$plugin_src" ] && [ ! -f "$target_plugin" ]; then
      mkdir -p "$(dirname "$target_plugin")"
      sed "s/^package com\.qwairahsoft\.app;/package $main_pkg;/" "$plugin_src" > "$target_plugin"
    fi
  fi

  if ! grep -q "QwairahAndroidPlugin" "$main_java"; then
    node -e '
const fs = require("fs");
const file = process.argv[1];
let src = fs.readFileSync(file, "utf8");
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
  fi
}

if [ -d "$ANDROID_MAIN" ]; then
  register_plugin_in_main_activity
fi

# 4. نسخ جميع الأصول والوسائط (بما في ذلك QwairahSoft_turorail.mp4 والصور) إلى assets/public و res/raw
if [ -d "$ANDROID_MAIN" ]; then
  mkdir -p "$ANDROID_ASSETS_PUBLIC" "$ANDROID_RES_RAW"
  cp -a "$WWW_DIR/." "$ANDROID_ASSETS_PUBLIC/"
  echo "Synced all repository files -> $ANDROID_ASSETS_PUBLIC"

  while IFS= read -r -d '' media_file; do
    base_name="$(basename "$media_file")"
    raw_name="$(echo "${base_name%.*}" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_]/_/g').${base_name##*.}"
    cp -f "$media_file" "$ANDROID_RES_RAW/$raw_name"
    echo "Copied raw media -> res/raw/$raw_name"
  done < <(find "$ROOT_DIR" -maxdepth 3 -type f \( \
    -iname "*.mp4" -o -iname "*.mp3" -o -iname "*.wav" -o -iname "*.ogg" \
    -o -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \
  \) -print0)
fi

# 5. توليد الشعار الخارجي للتطبيق (ic_launcher) مع خلفية زمردية لامعة ولمسات ذهبية دون قص
ICON_SOURCE=""
if [ -f "$ROOT_DIR/QWAIRAH_SOFT.png" ]; then
  ICON_SOURCE="$ROOT_DIR/QWAIRAH_SOFT.png"
elif [ -f "$ROOT_DIR/Generator_Qwairah_soft.png" ]; then
  ICON_SOURCE="$ROOT_DIR/Generator_Qwairah_soft.png"
elif [ -f "$ROOT_DIR/src/logo.webp" ]; then
  ICON_SOURCE="$ROOT_DIR/src/logo.webp"
fi

if [ -n "$ICON_SOURCE" ] && [ -d "$ANDROID_RES" ]; then
  echo "Building external launcher icons from: $ICON_SOURCE"

  # إزالة أي ملفات .webp متعارضة لـ ic_launcher
  find "$ANDROID_RES" -maxdepth 2 -name "ic_launcher*.webp" -delete 2>/dev/null || true

  # إعداد ألوان وخلفية زمردية-ذهبية للأيقونة التكيفية
  mkdir -p "$ANDROID_RES/values" "$ANDROID_RES/drawable" "$ANDROID_RES/mipmap-anydpi-v26"

  cat << 'XML_COLORS' > "$ANDROID_RES/values/qwairah_icon_colors.xml"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="qwairah_emerald_bg">#042417</color>
    <color name="qwairah_gold_accent">#ffd700</color>
</resources>
XML_COLORS

  cat << 'XML_BG' > "$ANDROID_RES/drawable/ic_launcher_background.xml"
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient
        android:type="linear"
        android:angle="135"
        android:startColor="#02140c"
        android:centerColor="#0b462d"
        android:endColor="#031b11" />
    <stroke android:width="3dp" android:color="#d4af37" />
</shape>
XML_BG

  cat << 'XML_ADAPTIVE' > "$ANDROID_RES/mipmap-anydpi-v26/ic_launcher.xml"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
XML_ADAPTIVE

  cat << 'XML_ADAPTIVE_ROUND' > "$ANDROID_RES/mipmap-anydpi-v26/ic_launcher_round.xml"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
XML_ADAPTIVE_ROUND

  declare -A DENSITIES=(
    ["mipmap-mdpi"]="48"
    ["mipmap-hdpi"]="72"
    ["mipmap-xhdpi"]="96"
    ["mipmap-xxhdpi"]="144"
    ["mipmap-xxxhdpi"]="192"
  )

  if command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1; then
    IM_CMD="magick"
    command -v magick >/dev/null 2>&1 || IM_CMD="convert"

    for folder in "${!DENSITIES[@]}"; do
      size="${DENSITIES[$folder]}"
      target_dir="$ANDROID_RES/$folder"
      mkdir -p "$target_dir"

      # إنشاء خلفية زمردية لامعة + لمسة ذهبية جانبية وتوسيط الشعار بالكامل دون قص
      inner_w=$((size * 76 / 100))
      inner_h=$((size * 76 / 100))

      $IM_CMD -size "${size}x${size}" "gradient:#02160d-#0b4a2f" \
        \( +clone -sparse-color Barycentric "0,0 #d4af37 ${size},0 #042417 0,${size} #042417 ${size},${size} #ffd700" -compose SoftLight -composite \) \
        \( "$ICON_SOURCE" -background none -resize "${inner_w}x${inner_h}" \) \
        -gravity center -compose Over -composite \
        "$target_dir/ic_launcher.png" || true

      cp -f "$target_dir/ic_launcher.png" "$target_dir/ic_launcher_round.png" || true

      $IM_CMD -size "${size}x${size}" xc:none \
        \( "$ICON_SOURCE" -background none -resize "${inner_w}x${inner_h}" \) \
        -gravity center -compose Over -composite \
        "$target_dir/ic_launcher_foreground.png" || true
    done
    echo "Generated glossy emerald & gold launcher icons across all mipmap densities."
  else
    for folder in "${!DENSITIES[@]}"; do
      target_dir="$ANDROID_RES/$folder"
      mkdir -p "$target_dir"
      cp -f "$ICON_SOURCE" "$target_dir/ic_launcher.png"
      cp -f "$ICON_SOURCE" "$target_dir/ic_launcher_round.png"
      cp -f "$ICON_SOURCE" "$target_dir/ic_launcher_foreground.png"
    done
    echo "ImageMagick not found; copied source icon to all mipmap folders."
  fi
fi

# 6. ضبط الصلاحيات
chmod +x "$ROOT_DIR/scripts/"*.sh "$ROOT_DIR/"*.sh 2>/dev/null || true
if [ -f "$ROOT_DIR/android/gradlew" ]; then
  chmod +x "$ROOT_DIR/android/gradlew"
fi
chmod -R u+rwX "$WWW_DIR" "$ROOT_DIR/scripts" "$ROOT_DIR/tools" 2>/dev/null || true
if [ -d "$ROOT_DIR/android" ]; then
  chmod -R u+rwX "$ROOT_DIR/android" 2>/dev/null || true
fi

echo "=================================================="
echo " setup-android.sh completed successfully!"
echo "=================================================="
