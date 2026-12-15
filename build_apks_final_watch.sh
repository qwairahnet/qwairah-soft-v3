#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"
mkdir -p .github/workflows apps/soft/www apps/generator/www android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public

cat << 'WF_EOF' > .github/workflows/build-apks.yml
name: Build Qwairah Soft & Generator APKs

on:
  push:
    branches:
      - main
  workflow_dispatch:

jobs:
  build-apks:
    runs-on: ubuntu-latest
    env:
      ANDROID_HOME: /usr/local/lib/android/sdk
      ANDROID_SDK_ROOT: /usr/local/lib/android/sdk

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: "22"

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: "temurin"
          java-version: "17"

      - name: Build web bundle
        run: |
          npm ci --no-audit --no-fund || npm install --no-audit --no-fund
          npm run build

      - name: Sync media assets and cordova variables
        run: |
          mkdir -p apps/soft/www apps/generator/www android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public
          [ -f www/index.html ] && cp -f www/index.html apps/soft/www/index.html || true
          if [ -f tools/activation_generator.html ]; then
            cp -f tools/activation_generator.html apps/generator/www/index.html
          elif [ -f QwairahSoft_actvation_panel.html ]; then
            cp -f QwairahSoft_actvation_panel.html apps/generator/www/index.html
          fi
          for f in QWAIRAH_SOFT.png Generator_Qwairah_soft.png logo.webp QwairahSoft_turorail.mp4; do
            [ -f "www/$f" ] && cp -f "www/$f" "apps/soft/www/$f" || true
            [ -f "$f" ] && cp -f "$f" "apps/soft/www/$f" || true
            [ -f "$f" ] && cp -f "$f" "apps/generator/www/$f" || true
          done
          cp -rf apps/soft/www/* android-soft/app/src/main/assets/public/ 2>/dev/null || true
          cp -rf apps/generator/www/* android-generator/app/src/main/assets/public/ 2>/dev/null || true
          for d in android-soft/capacitor-cordova-android-plugins android-generator/capacitor-cordova-android-plugins; do
            mkdir -p "$d"
            printf 'ext {\n    minSdkVersion = 23\n    compileSdkVersion = 34\n    targetSdkVersion = 34\n    cordovaAndroidVersion = "12.0.1"\n}\n' > "$d/cordova.variables.gradle"
          done

      - name: Build Qwairah Soft APK
        run: |
          cd android-soft
          chmod +x gradlew
          ./gradlew assembleDebug --no-daemon

      - name: Build Qwairah Generator APK
        run: |
          cd android-generator
          chmod +x gradlew
          ./gradlew assembleDebug --no-daemon

      - name: Collect APKs
        run: |
          mkdir -p apks
          cp android-soft/app/build/outputs/apk/debug/app-debug.apk apks/QwairahSoft-debug.apk
          cp android-generator/app/build/outputs/apk/debug/app-debug.apk apks/QwairahGenerator-debug.apk

      - name: Upload APKs Artifact
        uses: actions/upload-artifact@v4
        with:
          name: qwairah-apks
          path: apks/*.apk
WF_EOF

git add .github/workflows/build-apks.yml
git commit -m "Build Qwairah Soft and Qwairah Generator debug APKs" || true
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
      echo "تم بناء ملفات APK ورفع qwairah-apks بنجاح!"
    fi
    break
  fi
  sleep 15
done
