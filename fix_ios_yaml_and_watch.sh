#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo '=== 1. إصلاح اقتباس runner.temp في build-ios.yml ==='
if [ -f ".github/workflows/build-ios.yml" ]; then
  node -e '
    const fs = require("fs");
    const p = ".github/workflows/build-ios.yml";
    let yml = fs.readFileSync(p, "utf8");
    yml = yml.replace(/path:\s*\$\{\{\s*runner\.temp\s*\}\}\/([^\s\n]+)/g, "path: \"\${{ runner.temp }}/$1\"");
    fs.writeFileSync(p, yml, "utf8");
  '
fi

echo '=== 2. التحقق من ملفات cordova.variables.gradle ==='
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

echo '=== 3. رفع التعديلات إلى GitHub ==='
git add -A
git commit -m "Quote runner.temp path in build-ios workflow to fix YAML validation" || true
git push -f origin main

HEAD_SHA="$(git rev-parse HEAD)"
echo "=== 4. مراقبة البناء لـ commit ${HEAD_SHA:0:7} حتى الاكتمال ==="
sleep 8

while true; do
  RUNS_JSON="$(gh run list --limit 8 --json databaseId,workflowName,status,conclusion,headSha)"
  MATCHES="$(node -e '
    const runs = JSON.parse(process.argv[1]);
    const sha = process.argv[2];
    console.log(JSON.stringify(runs.filter(r => r.headSha === sha)));
  ' "$RUNS_JSON" "$HEAD_SHA")"

  COUNT="$(node -e 'console.log(JSON.parse(process.argv[1]).length)' "$MATCHES")"
  if [ "$COUNT" -eq 0 ]; then
    echo "[$(date +%H:%M:%S)] بانتظار بدء التشغيلات..."
    sleep 6
    continue
  fi

  STATUS_OUT="$(node -e '
    const items = JSON.parse(process.argv[1]);
    const pending = items.filter(x => x.status !== "completed");
    console.log("PENDING=" + pending.length);
    for (const x of items) {
      console.log("RUN|" + x.databaseId + "|" + x.workflowName + "|" + x.status + "|" + (x.conclusion || "running"));
    }
  ' "$MATCHES")"

  echo "[$(date +%H:%M:%S)] الحالة الحالية:"
  printf "%s\n" "$STATUS_OUT" | grep "^RUN|" | while IFS='|' read -r _ id wf st cn; do
    echo "  - [$id] $wf -> status: $st | conclusion: $cn"
  done

  PENDING_NUM="$(printf "%s\n" "$STATUS_OUT" | grep "^PENDING=" | cut -d= -f2)"
  if [ "$PENDING_NUM" -eq 0 ]; then
    echo ""
    echo '=== 5. انتهى البناء! النتيجة النهائية ==='
    printf "%s\n" "$STATUS_OUT" | grep "^RUN|" | while IFS='|' read -r _ id wf st cn; do
      echo "  ID=$id | Workflow=$wf | Conclusion=$cn"
      if [ "$cn" != "success" ]; then
        echo "  --- آخر 45 سطراً من سجل الفشل ($id) ---"
        gh run view "$id" --log-failed 2>/dev/null | tail -n 45 || gh run view "$id" --log 2>/dev/null | tail -n 45 || true
      fi
    done
    break
  fi

  sleep 15
done
