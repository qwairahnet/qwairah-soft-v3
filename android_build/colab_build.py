# شغّل هذه الخلايا في Google Colab (كل سطر !... في خلية)
# 1) ارفع مجلد android_build كاملاً (مع www/ التي فيها index.html والأيقونات) ثم:
# !apt-get update -qq && apt-get install -y -qq openjdk-17-jdk zip unzip autoconf libtool pkg-config zlib1g-dev libncurses5-dev libffi-dev libssl-dev
# !pip install -q buildozer cython==0.29.36
# %cd android_build
# !buildozer -v android debug
# 2) الملف الناتج: bin/qwairahsoft-1.0.0-*-debug.apk  — حمّله وثبّته.
