#!/usr/bin/env bash
set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLUGIN_SRC="$ROOT_DIR/native-plugins/com/qwairah/soft/QwairahNative.java"

TARGETS=()
for d in android android-soft android-generator; do
  if [ -d "$ROOT_DIR/$d/app/src/main" ]; then
    TARGETS+=("$ROOT_DIR/$d")
  fi
done

if [ "${#TARGETS[@]}" -eq 0 ]; then
  echo "No Android project directories found yet."
  exit 0
fi

for proj in "${TARGETS[@]}"; do
  MAIN_DIR="$proj/app/src/main"
  JAVA_PKG_DIR="$MAIN_DIR/java/com/qwairah/soft"
  RES_XML_DIR="$MAIN_DIR/res/xml"
  MANIFEST="$MAIN_DIR/AndroidManifest.xml"

  mkdir -p "$JAVA_PKG_DIR" "$RES_XML_DIR"

  # 1) نسخ QwairahNative.java
  if [ -f "$PLUGIN_SRC" ]; then
    cp -f "$PLUGIN_SRC" "$JAVA_PKG_DIR/QwairahNative.java"
  fi

  # 2) كتابة MainActivity.java مع تسجيل QwairahNative
  cat << 'JAVA_EOF' > "$JAVA_PKG_DIR/MainActivity.java"
package com.qwairah.soft;

import android.os.Bundle;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(QwairahNative.class);
        super.onCreate(savedInstanceState);
    }
}
JAVA_EOF

  # 3) إنشاء file_paths.xml لـ FileProvider
  cat << 'XML_EOF' > "$RES_XML_DIR/file_paths.xml"
<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <cache-path name="cache" path="." />
    <cache-path name="qwairah_share" path="qwairah_share/" />
    <cache-path name="qwairah_photos" path="qwairah_photos/" />
    <files-path name="files" path="." />
    <external-path name="external" path="." />
    <external-cache-path name="external_cache" path="." />
    <external-files-path name="external_files" path="." />
</paths>
XML_EOF

  # 4) تحديث AndroidManifest.xml بالأذونات وFileProvider
  if [ -f "$MANIFEST" ]; then
    node -e '
      const fs = require("fs");
      const p = process.argv[1];
      let xml = fs.readFileSync(p, "utf8");

      const perms = [
        "<uses-permission android:name=\"android.permission.INTERNET\" />",
        "<uses-permission android:name=\"android.permission.CAMERA\" />",
        "<uses-permission android:name=\"android.permission.RECORD_AUDIO\" />",
        "<uses-permission android:name=\"android.permission.READ_CONTACTS\" />",
        "<uses-permission android:name=\"android.permission.SEND_SMS\" />",
        "<uses-permission android:name=\"android.permission.READ_EXTERNAL_STORAGE\" android:maxSdkVersion=\"32\" />",
        "<uses-permission android:name=\"android.permission.WRITE_EXTERNAL_STORAGE\" android:maxSdkVersion=\"29\" />"
      ];

      for (const perm of perms) {
        const nameMatch = perm.match(/android:name="([^"]+)"/);
        if (nameMatch && !xml.includes(nameMatch[1])) {
          xml = xml.replace(/<manifest[^>]*>/, m => `${m}\n    ${perm}`);
        }
      }

      if (!xml.includes("android.hardware.camera")) {
        xml = xml.replace(/<manifest[^>]*>/, m => `${m}\n    <uses-feature android:name="android.hardware.camera" android:required="false" />`);
      }

      if (!xml.includes("androidx.core.content.FileProvider")) {
        const providerBlock = `
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>`;
        xml = xml.replace(/<\/application>/, `${providerBlock}\n    </application>`);
      }

      fs.writeFileSync(p, xml);
    ' "$MANIFEST"
  fi

  echo "Configured Android project: $proj"
done
