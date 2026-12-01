#!/usr/bin/env python3
"""Run once after `flutter create`. Adds what Many Hands needs on each platform:
microphone + speech permissions (voice), and the minimum OS versions Firebase requires."""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = root / path
    if not p.exists():
        print(f"skip (missing): {path}")
        return
    old = p.read_text()
    new = fn(old)
    if new != old:
        p.write_text(new)
        print(f"patched: {path}")
    else:
        print(f"already fine: {path}")


# ---- Android ----
def manifest(s):
    perms = [
        "android.permission.INTERNET",
        "android.permission.RECORD_AUDIO",
        "android.permission.BLUETOOTH",
        "android.permission.BLUETOOTH_CONNECT",
    ]
    add = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in s)
    if add:
        s = s.replace("<application", add + "    <application", 1)
    if "android.speech.RecognitionService" not in s:
        queries = (
            "    <queries>\n"
            '        <intent><action android:name="android.speech.RecognitionService"/></intent>\n'
            "    </queries>\n"
        )
        s = s.replace("<application", queries + "    <application", 1)
    return s


edit("android/app/src/main/AndroidManifest.xml", manifest)


def gradle(s):
    # Firebase needs Android 6.0 (API 23) or newer.
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", s)
    s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", s)
    return s


edit("android/app/build.gradle.kts", gradle)
edit("android/app/build.gradle", gradle)

# ---- iOS ----
def plist(s):
    if "NSMicrophoneUsageDescription" in s:
        return s
    keys = (
        "\t<key>NSMicrophoneUsageDescription</key>\n"
        "\t<string>Many Hands uses the microphone so you can speak instead of typing.</string>\n"
        "\t<key>NSSpeechRecognitionUsageDescription</key>\n"
        "\t<string>Many Hands turns what you say into text.</string>\n"
    )
    return s.replace("</dict>\n</plist>", keys + "</dict>\n</plist>", 1)


edit("ios/Runner/Info.plist", plist)


def podfile(s):
    if re.search(r"^platform :ios", s, re.M):
        return re.sub(r"^platform :ios.*$", "platform :ios, '15.0'", s, count=1, flags=re.M)
    if re.search(r"^# platform :ios", s, re.M):
        return re.sub(r"^# platform :ios.*$", "platform :ios, '15.0'", s, count=1, flags=re.M)
    return "platform :ios, '15.0'\n" + s


edit("ios/Podfile", podfile)
sys.exit(0)
