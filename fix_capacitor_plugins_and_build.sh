#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"
mkdir -p .github/workflows apps/soft/www apps/generator/www android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public

PLUGIN_GRADLE='apply plugin: '\''com.android.library'\''

android {
    namespace "capacitor.cordova.android.plugins"
    compileSdk rootProject.hasProperty("compileSdkVersion") ? rootProject.ext.compileSdkVersion : 34
    defaultConfig {
        minSdk rootProject.hasProperty("minSdkVersion") ? rootProject.ext.minSdkVersion : 23
        targetSdk rootProject.hasProperty("targetSdkVersion") ? rootProject.ext.targetSdkVersion : 34
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}

dependencies {
    implementation fileTree(dir: '\''src/main/libs'\'', include: ['\''*.jar'\''])
    implementation "androidx.appcompat:appcompat:$androidxAppCompatVersion"
}

if (file('\''cordova.variables.gradle'\'').exists()) {
    apply from: '\''cordova.variables.gradle'\''
}'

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
    mkdir -p "$proj/capacitor-cordova-android-plugins/src/main/libs" "$proj/app/src/main/assets/public"
    printf "%s\n" "$VAR_GRADLE" > "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle"
    [ -f "$proj/capacitor-cordova-android-plugins/build.gradle" ] || printf "%s\n" "$PLUGIN_GRADLE" > "$proj/capacitor-cordova-android-plugins/build.gradle"
  fi
done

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

      - name: Build web and sync assets
        run: |
          npm ci --no-audit --no-fund || npm install --no-audit --no-fund
          npm run build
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

      - name: Ensure capacitor-cordova-android-plugins gradle files exist
        run: |
          for proj in android-soft android-generator; do
            d="$proj/capacitor-cordova-android-plugins"
            mkdir -p "$d/src/main/libs"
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
            if [ ! -f "$d/build.gradle" ]; then
              cat << 'PLUG_EOF' > "$d/build.gradle"
apply plugin: 'com.android.library'

android {
    namespace "capacitor.cordova.android.plugins"
    compileSdk rootProject.hasProperty("compileSdkVersion") ? rootProject.ext.compileSdkVersion : 34
    defaultConfig {
        minSdk rootProject.hasProperty("minSdkVersion") ? rootProject.ext.minSdkVersion : 23
        targetSdk rootProject.hasProperty("targetSdkVersion") ? rootProject.ext.targetSdkVersion : 34
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}

dependencies {
    implementation fileTree(dir: 'src/main/libs', include: ['*.jar'])
    implementation "androidx.appcompat:appcompat:$androidxAppCompatVersion"
}

if (file('cordova.variables.gradle').exists()) {
    apply from: 'cordova.variables.gradle'
}
PLUG_EOF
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
WF_EOF

git add -A
git commit -m "Add build.gradle for capacitor-cordova-android-plugins" || true
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo "مراقبة البناء لـ commit ${HEAD_SHA:0:7} حتى الاكتمال..."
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
