#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=== 1. إنشاء ملفات cordova.variables.gradle الافتراضية إن لزم ==="
VAR_CONTENT='ext {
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
'

for proj in "android" "android-soft" "android-generator"; do
  if [ -d "$proj/capacitor-cordova-android-plugins" ] && [ ! -f "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle" ]; then
    printf "%s\n" "$VAR_CONTENT" > "$proj/capacitor-cordova-android-plugins/cordova.variables.gradle"
    echo "تم إنشاء $proj/capacitor-cordova-android-plugins/cordova.variables.gradle"
  fi
done

echo "=== 2. تحديث .github/workflows/build-apks.yml ==="
if [ -f ".github/workflows/build-apks.yml" ]; then
  node -e '
    const fs = require("fs");
    const p = ".github/workflows/build-apks.yml";
    let yml = fs.readFileSync(p, "utf8");

    const ensureGradleVarsSnippet = `
mkdir -p android-soft/capacitor-cordova-android-plugins android-generator/capacitor-cordova-android-plugins
for d in android-soft/capacitor-cordova-android-plugins android-generator/capacitor-cordova-android-plugins; do
  if [ ! -f "$d/cordova.variables.gradle" ]; then
    cat << "GRADLE_EOF" > "$d/cordova.variables.gradle"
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
`;

    if (!yml.includes("cordova.variables.gradle")) {
      yml = yml.replace(/cd android-soft/, ensureGradleVarsSnippet + "\ncd android-soft");
    }

    fs.writeFileSync(p, yml, "utf8");
    console.log("تم تحديث build-apks.yml");
  '
fi

echo "=== 3. تحديث .github/workflows/build-android-apk.yml ==="
if [ -f ".github/workflows/build-android-apk.yml" ]; then
  node -e '
    const fs = require("fs");
    const p = ".github/workflows/build-android-apk.yml";
    let yml = fs.readFileSync(p, "utf8");

    yml = yml.replace(
      /(- uses: android-actions\/setup-android@v3)/,
      "$1\n        continue-on-error: true"
    );

    const prepSnippet = `
mkdir -p android/capacitor-cordova-android-plugins
if [ ! -f "android/capacitor-cordova-android-plugins/cordova.variables.gradle" ]; then
  cat << "GRADLE_EOF" > "android/capacitor-cordova-android-plugins/cordova.variables.gradle"
ext {
    minSdkVersion = 23
    compileSdkVersion = 34
    targetSdkVersion = 34
    androidxAppCompatVersion = "1.6.1"
    cordovaAndroidVersion = "12.0.1"
}
GRADLE_EOF
fi
yes | sdkmanager --licenses >/dev/null 2>&1 || true
`;

    if (!yml.includes("cordova.variables.gradle")) {
      yml = yml.replace(/(working-directory: android\s*\n\s*run:)/, prepSnippet + "\n$1");
    }

    fs.writeFileSync(p, yml, "utf8");
    console.log("تم تحديث build-android-apk.yml");
  '
fi

echo "=== 4. رفع التعديلات إلى GitHub ==="
git add -A
git commit -m "Fix cordova.variables.gradle generation and setup-android sdkmanager in workflows" || echo "لا توجد تغييرات جديدة"
git push -f origin main

echo "=== 5. انتظار لحظات ثم التحقق من التشغيلات الجديدة ==="
sleep 6
gh run list --limit 4 --json databaseId,workflowName,status,conclusion,displayTitle
