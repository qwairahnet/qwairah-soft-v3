[app]
title = قـويــره سوفت
package.name = qwairahsoft
package.domain = com.qwairah
source.dir = .
source.include_exts = py,png,jpg,html,json,js,css
version = 1.0.0
requirements = python3,android
orientation = portrait
fullscreen = 0
icon.filename = %(source.dir)s/www/icon-512.png
presplash.filename = %(source.dir)s/www/icon-512.png
p4a.bootstrap = webview
p4a.port = 5000
android.permissions = CAMERA,READ_CONTACTS,READ_EXTERNAL_STORAGE,WRITE_EXTERNAL_STORAGE,INTERNET
android.api = 33
android.build_tools_version = 33.0.2
android.minapi = 24
android.archs = arm64-v8a, armeabi-v7a
android.accept_sdk_license = True

[buildozer]
log_level = 2
warn_on_root = 1
