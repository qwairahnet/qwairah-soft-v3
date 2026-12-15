#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=========================================="
echo "1. فحص كامل للسجل الأخير للتشغيلات"
echo "=========================================="
for rid in 49589977141 49589974497; do
  if gh run view "$rid" --json databaseId >/dev/null 2>&1; then
    echo ""
    echo ">>> تشغيل: $rid <<<"
    gh run view "$rid" 2>/dev/null || true
    echo "--- آخر 45 سطراً من السجل الكامل ---"
    gh run view "$rid" --log 2>/dev/null | tail -n 45 || true
  fi
done

echo ""
echo "=========================================="
echo "2. التأكد من عدم وجود ملفات android متعارضة مع npx cap add"
echo "=========================================="
# إذا كان مجلد android موجوداً في المستودع مع ملفات ناقصة، قد يتعارض مع npx cap add أو setup-android.sh
if [ -d "android" ] && [ ! -f "android/gradlew" ]; then
  echo "تحذير: مجلد android موجود لكن gradlew غير موجود!"
fi

echo ""
echo "=========================================="
echo "3. تحديث Workflow البناء المتكامل مع فحوصات واضحة لكل خطوة"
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

      - name: Install npm dependencies and build web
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

      - name: Prepare Cordova variables for Android modules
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
WF_APKS

echo ""
echo "=========================================="
echo "4. رفع التعديلات إلى GitHub"
echo "=========================================="
git add -A
git commit -m "Ensure full cordova.variables.gradle and clean APK build pipeline" || echo "لا توجد تغييرات جديدة"
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo ""
echo "=========================================="
echo "5. مراقبة مستمرة للبناء حتى الاكتمال (SHA: ${HEAD_SHA:0:7})"
echo "=========================================="

sleep 8

while true; do
  RUNS_JSON="$(gh run list --limit 8 --json databaseId,workflowName,status,conclusion,headSha)"
  MATCHING="$(node -e '
    const d = JSON.parse(process.argv[1]);
    const sha = process.argv[2];
    console.log(JSON.stringify(d.filter(x => x.headSha === sha)));
  ' "$RUNS_JSON" "$HEAD_SHA")"

  COUNT="$(node -e 'console.log(JSON.parse(process.argv[1]).length)' "$MATCHING")"
  if [ "$COUNT" -eq 0 ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء تشغيل workflows..."
    sleep 6
    continue
  fi

  STATUS_LINE="$(node -e '
    const items = JSON.parse(process.argv[1]);
    const pending = items.filter(x => x.status !== "completed");
    console.log("PENDING=" + pending.length);
    for (const x of items) {
      console.log("RUN|" + x.databaseId + "|" + x.workflowName + "|" + x.status + "|" + (x.conclusion || "in_progress"));
    }
  ' "$MATCHING")"

  echo "[$(date +%H:%M:%S)] تحديث الحالة:"
  printf "%s\n" "$STATUS_LINE" | grep "^RUN|" | while IFS='|' read -r _ id wf st cn; do
    echo "   - [$id] $wf -> status: $st | conclusion: $cn"
  done

  PENDING_NUM="$(printf "%s\n" "$STATUS_LINE" | grep "^PENDING=" | cut -d= -f2)"
  if [ "$PENDING_NUM" -eq 0 ]; then
    echo ""
    echo "=========================================="
    echo "6. اكتمل البناء! النتيجة النهائية:"
    echo "=========================================="
    printf "%s\n" "$STATUS_LINE" | grep "^RUN|" | while IFS='|' read -r _ id wf st cn; do
      echo "   ID=$id | Workflow=$wf | Conclusion=$cn"
      if [ "$cn" != "success" ]; then
        echo "   --- آخر 40 سطراً من سجل التشغيل $id ---"
        gh run view "$id" --log 2>/dev/null | tail -n 40 || true
      fi
    done
    break
  fi

  sleep 15
done
