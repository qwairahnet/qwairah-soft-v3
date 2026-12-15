#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=========================================="
echo "1. فحص آخر سجلات فشل قبل التعديل"
echo "=========================================="
for rid in 49589607117 49589603768; do
  if gh run view "$rid" --json databaseId >/dev/null 2>&1; then
    echo "--- سجل الفشل للتشغيل: $rid ---"
    gh run view "$rid" --log-failed 2>/dev/null | tail -n 35 || true
  fi
done

echo ""
echo "=========================================="
echo "2. توليد cordova.variables.gradle وضمان وجود الوسائط"
echo "=========================================="
VAR_GRADLE='ext {
    minSdkVersion = rootProject.hasProperty("minSdkVersion") ? rootProject.ext.minSdkVersion : 23
    compileSdkVersion = rootProject.hasProperty("compileSdkVersion") ? rootProject.ext.compileSdkVersion : 34
    targetSdkVersion = rootProject.hasProperty("targetSdkVersion") ? rootProject.ext.targetSdkVersion : 34
    androidxActivityVersion = rootProject.hasProperty("androidxActivityVersion") ? rootProject.ext.androidxActivityVersion : "1.8.0"
    androidxAppCompatVersion = rootProject.hasProperty("androidxAppCompatVersion") ? rootProject.ext.androidxAppCompatVersion : "1.6.1"
    androidxCoreKtxVersion = rootProject.hasProperty("androidxCoreKtxVersion") ? rootProject.ext.androidxCoreKtxVersion : "1.12.0"
    androidxFragmentVersion = rootProject.hasProperty("androidxFragmentVersion") ? rootProject.ext.androidxFragmentVersion : "1.6.2"
    androidxWebkitVersion = rootProject.hasProperty("androidxWebkitVersion") ? rootProject.ext.androidxWebkitVersion : "1.9.0"
    junitVersion = rootProject.hasProperty("junitVersion") ? rootProject.ext.junitVersion : "4.13.2"
    androidxJunitVersion = rootProject.hasProperty("androidxJunitVersion") ? rootProject.ext.androidxJunitVersion : "1.1.5"
    androidxEspressoCoreVersion = rootProject.hasProperty("androidxEspressoCoreVersion") ? rootProject.ext.androidxEspressoCoreVersion : "3.5.1"
    cordovaAndroidVersion = rootProject.hasProperty("cordovaAndroidVersion") ? rootProject.ext.cordovaAndroidVersion : "12.0.1"
}'

for proj in "android" "android-soft" "android-generator"; do
  mkdir -p "$proj/capacitor-cordova-android-plugins" "$proj/app/src/main/assets/public"
  if [ ! -f "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle" ]; then
    printf "%s\n" "$VAR_GRADLE" > "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle"
  fi
done

for target_dir in "www" "apps/soft/www" "apps/generator/www" "dist" "android-soft/app/src/main/assets/public" "android-generator/app/src/main/assets/public"; do
  mkdir -p "$target_dir"
  [ -f "apps/soft/www/QWAIRAH_SOFT.png" ] && [ "$target_dir" != "apps/soft/www" ] && cp -f "apps/soft/www/QWAIRAH_SOFT.png" "$target_dir/QWAIRAH_SOFT.png" || true
  [ -f "Generator_Qwairah_soft.png" ] && cp -f "Generator_Qwairah_soft.png" "$target_dir/Generator_Qwairah_soft.png" || true
  [ -f "src/logo.webp" ] && cp -f "src/logo.webp" "$target_dir/logo.webp" || true
  [ -f "QwairahSoft_turorail.mp4" ] && cp -f "QwairahSoft_turorail.mp4" "$target_dir/QwairahSoft_turorail.mp4" || true
done

if [ -d "apps/soft/www" ]; then
  cp -rf apps/soft/www/* android-soft/app/src/main/assets/public/ 2>/dev/null || true
fi
if [ -d "apps/generator/www" ]; then
  cp -rf apps/generator/www/* android-generator/app/src/main/assets/public/ 2>/dev/null || true
fi

echo ""
echo "=========================================="
echo "3. كتابة ملفات Workflow بنظام YAML نظيف ومضمون"
echo "=========================================="
mkdir -p .github/workflows

cat << 'WF_APKS' > .github/workflows/build-apks.yml
name: Build Qwairah Soft & Generator APKs

on:
  workflow_dispatch:
  push:
    branches: [ main ]

jobs:
  build-android:
    runs-on: ubuntu-latest
    env:
      ANDROID_HOME: /usr/local/lib/android/sdk
      ANDROID_SDK_ROOT: /usr/local/lib/android/sdk

    steps:
      - uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '22'

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Accept Android SDK Licenses
        run: |
          if [ -d "$ANDROID_HOME/cmdline-tools/latest/bin" ]; then
            yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" --licenses >/dev/null || true
          elif [ -d "$ANDROID_HOME/cmdline-tools/16.0/bin" ]; then
            yes | "$ANDROID_HOME/cmdline-tools/16.0/bin/sdkmanager" --sdk_root="$ANDROID_HOME" --licenses >/dev/null || true
          fi

      - name: Install npm dependencies and build web
        run: |
          npm ci || npm install
          npm run build
          mkdir -p apps/soft/www apps/generator/www android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public
          cp -f www/index.html apps/soft/www/index.html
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
          cp -rf apps/soft/www/* android-soft/app/src/main/assets/public/
          cp -rf apps/generator/www/* android-generator/app/src/main/assets/public/

      - name: Prepare Cordova variables for Android modules
        run: |
          for d in android-soft/capacitor-cordova-android-plugins android-generator/capacitor-cordova-android-plugins; do
            mkdir -p "$d"
            if [ ! -f "$d/cordova.variables.gradle" ]; then
              cat << 'GRADLE_EOF' > "$d/cordova.variables.gradle"
ext {
    minSdkVersion = 23
    compileSdkVersion = 34
    targetSdkVersion = 34
    androidxAppCompatVersion = "1.6.1"
    cordovaAndroidVersion = "12.0.1"
}
GRADLE_EOF
            fi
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
WF_APKS

cat << 'WF_APK' > .github/workflows/build-android-apk.yml
name: Build Qwairah Soft Android APK

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

jobs:
  build-apk:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-node@v4
        with:
          node-version: '20'

      - uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - uses: android-actions/setup-android@v3
        continue-on-error: true

      - name: Install dependencies
        run: npm install --no-audit --no-fund

      - name: Build web bundle (www/index.html)
        run: npm run build

      - name: Add Android platform
        run: |
          if [ ! -d android ]; then npx cap add android; fi

      - name: Apply native overrides (plugin, permissions, icons)
        run: |
          sudo apt-get update -y && sudo apt-get install -y imagemagick || true
          bash scripts/setup-android.sh || true
          mkdir -p android/capacitor-cordova-android-plugins android/app/src/main/assets/public
          if [ ! -f "android/capacitor-cordova-android-plugins/cordova.variables.gradle" ]; then
            cat << 'GRADLE_EOF' > "android/capacitor-cordova-android-plugins/cordova.variables.gradle"
ext {
    minSdkVersion = 23
    compileSdkVersion = 34
    targetSdkVersion = 34
    androidxAppCompatVersion = "1.6.1"
    cordovaAndroidVersion = "12.0.1"
}
GRADLE_EOF
          fi

      - name: Sync Capacitor
        run: npx cap sync android

      - name: Build debug APK
        working-directory: android
        run: |
          chmod +x gradlew
          ./gradlew assembleDebug --no-daemon

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: qwairah-soft-debug-apk
          path: android/app/build/outputs/apk/debug/*.apk
WF_APK

echo ""
echo "=========================================="
echo "4. رفع التعديلات إلى GitHub"
echo "=========================================="
git add -A
git commit -m "Stabilize workflows, cordova.variables.gradle, and media assets" || echo "لا توجد تغييرات جديدة"
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo ""
echo "=========================================="
echo "5. مراقبة البناء على GitHub Actions (SHA: ${HEAD_SHA:0:7})"
echo "=========================================="

sleep 8

for attempt in $(seq 1 60); do
  RUNS_JSON="$(gh run list --limit 8 --json databaseId,workflowName,status,conclusion,headSha)"
  MATCHING="$(node -e '
    const d = JSON.parse(process.argv[1]);
    const sha = process.argv[2];
    const items = d.filter(x => x.headSha === sha);
    console.log(JSON.stringify(items));
  ' "$RUNS_JSON" "$HEAD_SHA")"

  COUNT="$(node -e 'console.log(JSON.parse(process.argv[1]).length)' "$MATCHING")"
  if [ "$COUNT" -eq 0 ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء تشغيل workflows للـ commit ${HEAD_SHA:0:7}..."
    sleep 6
    continue
  fi

  PENDING="$(node -e '
    const items = JSON.parse(process.argv[1]);
    const pending = items.filter(x => x.status !== "completed");
    console.log(pending.length);
    for (const x of items) {
      console.log(`  - [${x.databaseId}] ${x.workflowName}: status=${x.status} conclusion=${x.conclusion || "pending"}`);
    }
  ' "$MATCHING")"

  echo "[$(date +%H:%M:%S)] حالة التشغيلات الحالية:"
  printf "%s\n" "$PENDING" | tail -n +"2"

  PENDING_COUNT="$(printf "%s\n" "$PENDING" | head -n 1)"
  if [ "$PENDING_COUNT" -eq 0 ]; then
    echo ""
    echo "=========================================="
    echo "6. انتهت جميع تشغيلات البناء! عرض النتيجة النهائية"
    echo "=========================================="
    node -e '
      const items = JSON.parse(process.argv[1]);
      for (const x of items) {
        console.log(`ID=${x.databaseId} | Workflow=${x.workflowName} | Result=${x.conclusion}`);
      }
    ' "$MATCHING"

    FAILED_IDS="$(node -e '
      const items = JSON.parse(process.argv[1]);
      console.log(items.filter(x => x.conclusion !== "success").map(x => x.databaseId).join(" "));
    ' "$MATCHING")"

    if [ -n "$FAILED_IDS" ]; then
      for fid in $FAILED_IDS; do
        echo ""
        echo "=== تفاصيل فشل التشغيل $fid ==="
        gh run view "$fid" --log-failed 2>/dev/null | tail -n 50 || true
      done
      exit 1
    else
      echo "نجحت جميع عمليات البناء وتم رفع الـ Artifacts بنجاح!"
      exit 0
    fi
  fi

  sleep 12
done

echo "انتهت مهلة المراقبة التلقائية في Termux؛ يمكنك إكمال المتابعة بالأمر: gh run list --limit 4"
