#!/usr/bin/env bash
set -e

TARGETS=()
[ -d "android-soft" ] && TARGETS+=("android-soft")
[ -d "android-generator" ] && TARGETS+=("android-generator")

if [ ${#TARGETS[@]} -eq 0 ]; then
  echo "لم يتم العثور على مجلدي android-soft أو android-generator"
  exit 1
fi

for APP_DIR in "${TARGETS[@]}"; do
  echo "Configuring compatibility for: $APP_DIR"

  # معالجة نقص cordova.variables.gradle إذا كان مستدعى في capacitor.build.gradle
  CORDOVA_GRADLE="$APP_DIR/capacitor-cordova-android-plugins/cordova.variables.gradle"
  CAP_BUILD_GRADLE="$APP_DIR/app/capacitor.build.gradle"
  if [ -f "$CAP_BUILD_GRADLE" ] && grep -q "cordova.variables.gradle" "$CAP_BUILD_GRADLE" && [ ! -f "$CORDOVA_GRADLE" ]; then
    mkdir -p "$(dirname "$CORDOVA_GRADLE")"
    cat << 'CORDOVA_EOF' > "$CORDOVA_GRADLE"
ext {
    cdvMinSdkVersion = 22
}
CORDOVA_EOF
  fi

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
