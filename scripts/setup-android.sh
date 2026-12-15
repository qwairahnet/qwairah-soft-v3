#!/usr/bin/env bash
# يُشغَّل بعد: npx cap add android  (وقبل cap sync / gradlew)
set -euo pipefail
cd "$(dirname "$0")/.."
A=android
[ -d "$A" ] || { echo "مجلد android غير موجود — شغّل: npx cap add android"; exit 1; }

PKG_DIR="$A/app/src/main/java/com/qwairah/soft"
mkdir -p "$PKG_DIR"
cp android-overrides/java/*.java "$PKG_DIR/"
# إن وُجد MainActivity في حزمة أخرى (قوالب Capacitor تستخدم appId) فاحذفه
find "$A/app/src/main/java" -name MainActivity.java ! -path "$PKG_DIR/*" -delete || true

# الصلاحيات + رؤية خدمة التعرف على الصوت (أندرويد 11+)
MF="$A/app/src/main/AndroidManifest.xml"
python3 - "$MF" <<'PY'
import sys,re
p=sys.argv[1];s=open(p,encoding='utf-8').read()
perms=['android.permission.INTERNET','android.permission.RECORD_AUDIO','android.permission.CAMERA','android.permission.MODIFY_AUDIO_SETTINGS','android.permission.SEND_SMS','android.permission.READ_CONTACTS']
add=''.join('    <uses-permission android:name="%s" />\n'%x for x in perms if x not in s)
q='' if 'RECOGNIZE_SPEECH' in s else '    <queries>\n        <intent><action android:name="android.speech.action.RECOGNIZE_SPEECH" /></intent>\n        <intent><action android:name="android.intent.action.SEND" /><data android:mimeType="*/*" /></intent>\n    </queries>\n'
pk='' if 'com.whatsapp' in s else '    <queries>\n        <package android:name="com.whatsapp" />\n        <package android:name="com.whatsapp.w4b" />\n    </queries>\n'
s=s.replace('<application',add+q+pk+'    <application',1)
open(p,'w',encoding='utf-8').write(s)
PY

# أيقونات التطبيق من الصورة الأصلية (ImageMagick إن توفّر)
if command -v convert >/dev/null 2>&1; then
  declare -A SZ=( [mdpi]=48 [hdpi]=72 [xhdpi]=96 [xxhdpi]=144 [xxxhdpi]=192 )
  for d in "${!SZ[@]}"; do
    s=${SZ[$d]}; dir="$A/app/src/main/res/mipmap-$d"; mkdir -p "$dir"
    convert android-overrides/icon-1024.png -resize ${s}x${s} "$dir/ic_launcher.png"
    cp "$dir/ic_launcher.png" "$dir/ic_launcher_round.png"
    convert android-overrides/icon-fg-1024.png -resize $((s*9/4))x$((s*9/4)) "$dir/ic_launcher_foreground.png" || true
  done
  rm -rf "$A/app/src/main/res/mipmap-anydpi-v26" || true
else
  echo "تنبيه: ImageMagick غير متوفر — سيبقى أيقونة Capacitor الافتراضية"
fi

# اسم التطبيق
sed -i 's#<string name="app_name">[^<]*</string>#<string name="app_name">قويره سوفت</string>#; s#<string name="title_activity_main">[^<]*</string>#<string name="title_activity_main">قويره سوفت</string>#' "$A/app/src/main/res/values/strings.xml" || true
echo "تم تجهيز مشروع أندرويد."

# Widen Android compatibility (minSdk 22 + armeabi-v7a & arm64-v8a ABIs) for both apps
TARGETS=()
[ -d "android-soft" ] && TARGETS+=("android-soft")
[ -d "android-generator" ] && TARGETS+=("android-generator")
if [ ${#TARGETS[@]} -eq 0 ] && [ -n "${A:-}" ] && [ -d "$A" ]; then
  TARGETS+=("$A")
fi

for APP_DIR in "${TARGETS[@]}"; do
  if [ -f "$APP_DIR/variables.gradle" ]; then
    sed -i -E "s/(minSdkVersion[[:space:]]*=[[:space:]]*)[0-9]+/\122/" "$APP_DIR/variables.gradle"
  fi

  if [ -f "$APP_DIR/app/build.gradle" ]; then
    python3 - "$APP_DIR/app/build.gradle" <<'GRADLE_PY'
import sys, re
gp = sys.argv[1]
g = open(gp, encoding="utf-8").read()
g = re.sub(r"(minSdkVersion\s+)[0-9]+", r"\g<1>22", g)
if "abiFilters" not in g:
    ndk_block = '        ndk {\n            abiFilters "armeabi-v7a", "arm64-v8a"\n        }\n'
    g = re.sub(
        r"(defaultConfig\s*\{[\s\S]*?versionName\s+[^\n]+\n)",
        r"\1" + ndk_block,
        g,
        count=1
    )
open(gp, "w", encoding="utf-8").write(g)
GRADLE_PY
  fi
done
