[app]

# (str) Title of your application
title = قـويــره سوفت - QWAIRAH SOFT

# (str) Package name
package.name = qwairahsoft

# (str) Package domain (needed for android/ios packaging)
package.domain = com.qwairah

# (str) Source code where the main.py lives
source.dir = .

# (list) Source files to include (let everything)
source.include_exts = py,png,jpg,kv,atlas,json,html,css,js,woff,woff2,ttf,ico

# (list) Source files to exclude
source.exclude_dirs = tests,bin,venv,__pycache__

# (str) Application versioning
version = 1.0.0

# (list) Application requirements
requirements = python3,kivy==2.2.1,android,pyjnius

# (str) Presplash of the application
presplash.filename = %(source.dir)s/presplash.png

# (str) Icon of the application
icon.filename = %(source.dir)s/icon.png

# (str) Supported orientation (landscape, sensorLandscape, portrait or all)
orientation = portrait

# (bool) Indicate if the application should be fullscreen or not
fullscreen = 0

# (int) Target Android API, should be as high as possible.
android.api = 33

# (int) Minimum API your APK / AAB will support.
android.minapi = 21

# (int) Android SDK version to use
android.sdk = 33

# (str) Android NDK version to use
android.ndk = 25b

# (str) Android NDK directory (if empty, it will be automatically downloaded.)
#android.ndk_path =

# (str) Android SDK directory (if empty, it will be automatically downloaded.)
#android.sdk_path =

# (str) The Android arch to build for, choices: armeabi-v7a, arm64-v8a, x86, x86_64
# In past, was ``android.arch``
android.archs = arm64-v8a, armeabi-v7a

# (bool) enables Android auto backup feature (Android API >=23)
android.allow_backup = True

# (str) Android logcat filters to use
android.logcat_filters = *:S python:D

# (list) Android application permissions
android.permissions = INTERNET,ACCESS_NETWORK_STATE,READ_EXTERNAL_STORAGE,WRITE_EXTERNAL_STORAGE,CAMERA

# (str) Bootstrap to use for the project
p4a.bootstrap = sdl2

# (str) python-for-android fork to use, defaults to upstream (kivy)
#p4a.fork = kivy

# (str) python-for-android branch to use
#p4a.branch = master

# (str) OUYA Console category. Should be one of GAME or APP
# If you leave this blank, OUYA will classify your app as APP
# android.ouya.category = GAME

# (list) Java classes to add as activities to the manifest
#android.add_activities = com.example.ExampleActivity

# (str) Intent filters
#android.manifest.intent_filters =

# (str) Android additional libraries to copy into libs/armeabi
# android.add_libs_armeabi = libs/android/*.so

# (str) Filename to the hook for p4a
# p4a.hook = 

# (bool) If True, then skip trying to update the Android sdk
# This can be useful to avoid excess Internet downloads or save time
# when an update is due and you just want to test/build your package
android.skip_update = False

# (bool) If True, then automatically accept SDK license
# agreements. This is intended for automation only. If set to False,
# the default, you will be shown the license when first running
# buildozer.
android.accept_sdk_license = True

# (str) Android entry point, default is ok for Kivy-based app
android.entrypoint = org.kivy.android.PythonActivity

# (str) Full name including package path of the Java class that implements Python Service
# use that to set custom Java code for your service, set/class name and optionally a package name
#android.service_class_name = org.kivy.android.PythonService

# (str) Android app theme, default is ok for Kivy-based app
android.apptheme = "@android:style/Theme.NoTitleBar"

# (list) Pattern to whitelist for the whole project
#android.whitelist =

# (str) Path to a custom whitelist file
#android.whitelist_requirements =

# (str) Path to a sign .keystore file which contains a key to sign the debug or release build
#android.keystore =

# (str) Alias of the key contained in your .keystore file
#android.keyalias =

# (list) Android application meta-data to set (key=value format)
#android.meta_data =

# (list) Android library project to add (will be added in the
# temporary build directory).
#android.library_references =

# (bool) Enable AndroidX support. Enable when 'android.gradle_dependencies'
# contain an 'androidx' package, or when used in react-native-webview.
android.enable_androidx = True

# (str) Android Gradle dependencies to add
android.gradle_dependencies = androidx.webkit:webkit:1.7.0

# (str) Java compilation options
android.add_compile_options = "sourceCompatibility = 1.8", "targetCompatibility = 1.8"

# (str) Gradle repositories to add
#android.add_gradle_repositories =

# (str) Java files to add to the android project (can be java or a directory containing the files)
#android.add_src =

# (bool) Whether to copy libs to libs/armeabi
#android.copy_libs = 1

# iOS specific
[buildozer]

# (int) Log level (0 = error only, 1 = info, 2 = debug (with command output))
log_level = 2

# (int) Display warning if buildozer is run as root (0 = False, 1 = True)
warn_on_root = 1

# (str) Path to build artifact storage, absolute or relative to spec file
build_dir = ./.buildozer

# (str) Path to build output (i.e. .apk, .aab, .ipa) storage
bin_dir = ./bin
