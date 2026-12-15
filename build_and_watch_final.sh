#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=== 1. فحص مجلدات البناء ==="
for d in android-soft android-generator; do
  if [ -d "$d" ]; then
    echo "$d موجود:"
    ls -la "$d" | head -n 15
  else
    echo "$d غير موجود!"
  fi
done

echo ""
echo "=== 2. تجهيز ملفات الوسائط وملفات cordova.variables.gradle ==="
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

for proj in "android-soft" "android-generator"; do
  if [ -d "$proj" ]; then
    mkdir -p "$proj/capacitor-cordova-android-plugins" "$proj/app/src/main/assets/public"
    printf "%s\n" "$VAR_GRADLE" > "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle"
  fi
done

echo ""
echo "=== 3. تحديث .github/workflows/build-apks.yml ==="
cat << 'WF_EOF' > .github/workflows/build-apks.yml
name: Build Qwairah Soft & Generator APKs

on:
  push:
    branches:
      - main
  workflow_dispatch: {}

jobs:
  build-android:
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
          node-version: '22'

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Build web and sync media assets
        run: |
          npm ci --no-audit --no-fund || npm install --no-audit --no-fund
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

      - name: Ensure cordova.variables.gradle exists
        run: |
          for d in android-soft/capacitor-cordova-android-plugins android-generator/capacitor-cordova-android-plugins; do
            mkdir -p "$d"
            cat << 'GRADLE_EOF' > "$d/cordova.variables.gradle"
ext {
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
}
GRADLE_EOF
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

echo ""
echo "=== 4. رفع التعديلات إلى GitHub ==="
git add -A
git commit -m "Normalize build-apks workflow schema and android build modules" || true
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo ""
echo "=== 5. مراقبة البناء لـ commit ${HEAD_SHA:0:7} حتى الانتهاء ==="
sleep 8

while true; do
  RUNS_JSON="$(gh run list --limit 6 --json databaseId,workflowName,status,conclusion,headSha)"
  MATCHES="$(node -e '
    const runs = JSON.parse(process.argv[1]);
    const sha = process.argv[2];
    const list = runs.filter(r => r.headSha === sha && r.workflowName.includes("build-apks"));
    console.log(JSON.stringify(list));
  ' "$RUNS_JSON" "$HEAD_SHA")"

  COUNT="$(node -e 'console.log(JSON.parse(process.argv[1]).length)' "$MATCHES")"
  if [ "$COUNT" -eq 0 ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء تشغيل build-apks.yml..."
    sleep 6
    continue
  fi

  RUN_ID="$(node -e 'console.log(JSON.parse(process.argv[1])[0].databaseId)' "$MATCHES")"
  STATUS="$(node -e 'console.log(JSON.parse(process.argv[1])[0].status)' "$MATCHES")"
  CONCLUSION="$(node -e 'console.log(JSON.parse(process.argv[1])[0].conclusion || "")' "$MATCHES")"

  echo "[$(date +%H:%M:%S)] Run ID: $RUN_ID | status: $STATUS | conclusion: ${CONCLUSION:-running}"

  if [ "$STATUS" = "completed" ]; then
    echo ""
    echo "=== النتيجة النهائية للتشغيل $RUN_ID: $CONCLUSION ==="
    if [ "$CONCLUSION" != "success" ]; then
      gh run view "$RUN_ID" || true
      gh run view "$RUN_ID" --log-failed 2>/dev/null | tail -n 50 || true
      exit 1
    fi
    echo "تم بناء ملفات APK ورفع qwairah-apks بنجاح!"
    exit 0
  fi

  sleep 15
done
