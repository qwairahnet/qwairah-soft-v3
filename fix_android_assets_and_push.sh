#!/usr/bin/env bash
set -euo pipefail

cd "$HOME/repo_build"

echo "=== 1. إنشاء مجلدات assets/public ونسخ الملفات والوسائط ==="
mkdir -p android-soft/app/src/main/assets/public android-generator/app/src/main/assets/public

if [ -d "apps/soft/www" ]; then
  cp -rf apps/soft/www/* android-soft/app/src/main/assets/public/
fi

if [ -d "apps/generator/www" ]; then
  cp -rf apps/generator/www/* android-generator/app/src/main/assets/public/
fi

echo "=== 2. تحديث ملفات workflow لضمان وجود assets/public ونسخ جميع الملفات ==="
node -e '
const fs = require("fs");
const path = require("path");

const wfDir = ".github/workflows";
if (!fs.existsSync(wfDir)) process.exit(0);

for (const file of fs.readdirSync(wfDir)) {
  if (!file.endsWith(".yml") && !file.endsWith(".yaml")) continue;
  const fullPath = path.join(wfDir, file);
  let yml = fs.readFileSync(fullPath, "utf8");
  let changed = false;

  if (yml.includes("android-soft/app/src/main/assets/public/index.html")) {
    yml = yml.replace(
      /cp\s+apps\/soft\/www\/index\.html\s+android-soft\/app\/src\/main\/assets\/public\/index\.html/g,
      "mkdir -p android-soft/app/src/main/assets/public && cp -rf apps/soft/www/* android-soft/app/src/main/assets/public/"
    );
    changed = true;
  }

  if (yml.includes("android-generator/app/src/main/assets/public/index.html")) {
    yml = yml.replace(
      /cp\s+apps\/generator\/www\/index\.html\s+android-generator\/app\/src\/main\/assets\/public\/index\.html/g,
      "mkdir -p android-generator/app/src/main/assets/public && cp -rf apps/generator/www/* android-generator/app/src/main/assets/public/"
    );
    changed = true;
  }

  if (changed) {
    fs.writeFileSync(fullPath, yml, "utf8");
    console.log("تم تحديث:", fullPath);
  }
}
'

echo "=== 3. التحقق من وجود الملفات في assets/public ==="
ls -lh android-soft/app/src/main/assets/public/ android-generator/app/src/main/assets/public/

echo "=== 4. رفع التعديلات إلى GitHub ==="
git add -A
git commit -m "Create android assets/public dirs and copy all web media in workflow" || echo "لا توجد تغييرات جديدة"
git push -f origin main

echo "=== 5. انتظار لحظات ثم فحص حالة GitHub Actions ==="
sleep 5
gh run list --limit 4 --json databaseId,workflowName,conclusion,displayTitle
