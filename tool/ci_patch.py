"""Правки, которые нужны после `flutter create` в CI.

1. Разрешение на уведомления (Android 13+).
2. Core library desugaring — требует flutter_local_notifications.
3. Папка assets/g (GIF-пакеты из архивов) попадает в сборку.
Запуск из корня проекта: python3 tool/ci_patch.py
"""
import os, re, sys

ROOT = os.getcwd()

def patch(path, fn):
    with open(path, encoding='utf-8') as f:
        s = f.read()
    new = fn(s)
    if new == s:
        print('no change:', path)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(new)
    print('patched:', path)

# 1. Manifest
manifest = os.path.join(ROOT, 'android/app/src/main/AndroidManifest.xml')
def add_perm(s):
    if 'POST_NOTIFICATIONS' in s:
        return s
    return re.sub(r'(<manifest[^>]*>)',
                  r'\1\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
                  s, count=1)
patch(manifest, add_perm)

# 2. Gradle (Kotlin DSL или Groovy)
kts = os.path.join(ROOT, 'android/app/build.gradle.kts')
groovy = os.path.join(ROOT, 'android/app/build.gradle')
if os.path.exists(kts):
    def gradle_kts(s):
        if 'coreLibraryDesugaring' in s:
            return s
        s = s.replace('android {',
                      'android {\n    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n    }',
                      1)
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        return s
    patch(kts, gradle_kts)
elif os.path.exists(groovy):
    def gradle_groovy(s):
        if 'coreLibraryDesugaring' in s:
            return s
        s = s.replace('android {',
                      'android {\n    compileOptions {\n        coreLibraryDesugaringEnabled true\n    }',
                      1)
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
        return s
    patch(groovy, gradle_groovy)
else:
    print('gradle file not found', file=sys.stderr)
    sys.exit(1)

# 3. Папка с GIF-пакетами
pubspec = os.path.join(ROOT, 'pubspec.yaml')
def add_assets(s):
    if 'assets/g/' in s:
        return s
    return s.replace('    - assets/data.json', '    - assets/data.json\n    - assets/g/', 1)
patch(pubspec, add_assets)
