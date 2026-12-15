#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

mkdir -p .github/workflows apps/soft/www apps/generator/www android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public

cat << 'WF_EOF' > .github/workflows/build-apks.yml
name: Build Qwairah Soft and Generator APKs

on:
  push:
    branches:
      - main
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    env:
      ANDROID_HOME: /usr/local/lib/android/sdk
      ANDROID_SDK_ROOT: /usr/local/lib/android/sdk
    steps:
      - name: Checkout code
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

      - name: Build web and sync assets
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

sed -i 's/\r$//' .github/workflows/build-apks.yml

git add -A
git commit -m "Simplify workflow trigger syntax and ensure LF line endings" || true
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo "مراقبة البناء لـ commit ${HEAD_SHA:0:7} حتى الانتهاء..."
sleep 8

while true; do
  RUNS_JSON="$(gh run list --limit 6 --json databaseId,workflowName,status,conclusion,headSha)"
  MATCHES="$(node -e '
    const runs = JSON.parse(process.argv[1]);
    const sha = process.argv[2];
    console.log(JSON.stringify(runs.filter(r => r.headSha === sha)));
  ' "$RUNS_JSON" "$HEAD_SHA")"

  COUNT="$(node -e 'console.log(JSON.parse(process.argv[1]).length)' "$MATCHES")"
  if [ "$COUNT" -eq 0 ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء التشغيل..."
    sleep 6
    continue
  fi

  RUN_ID="$(node -e 'console.log(JSON.parse(process.argv[1])[0].databaseId)' "$MATCHES")"
  STATUS="$(node -e 'console.log(JSON.parse(process.argv[1])[0].status)' "$MATCHES")"
  CONCLUSION="$(node -e 'console.log(JSON.parse(process.argv[1])[0].conclusion || "")' "$MATCHES")"

  echo "[$(date +%H:%M:%S)] Run ID: $RUN_ID | status: $STATUS | conclusion: ${CONCLUSION:-running}"

  if [ "$STATUS" = "completed" ]; then
    echo "النتيجة النهائية: $CONCLUSION"
    if [ "$CONCLUSION" != "success" ]; then
      gh run view "$RUN_ID" || true
      gh run view "$RUN_ID" --log-failed 2>/dev/null | tail -n 60 || gh run view "$RUN_ID" --log 2>/dev/null | tail -n 60 || true
    fi
    break
  fi

  sleep 15
done
