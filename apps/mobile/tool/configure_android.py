from pathlib import Path
import re

manifest = Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    raise SystemExit("AndroidManifest.xml not found. Run flutter create first.")

content = manifest.read_text()
application = re.search(r"<application\\b[^>]*>", content)
if not application:
    raise SystemExit("Could not find the Android application manifest element.")

tag = application.group(0)
tag = re.sub(r'\\s+android:label="[^"]*"', "", tag)
tag = re.sub(r'\\s+android:icon="[^"]*"', "", tag)
tag = tag[:-1] + ' android:label="HER-NET" android:icon="@drawable/hernet_launcher_icon">'
content = content[:application.start()] + tag + content[application.end():]
manifest.write_text(content)

icon = Path("android/app/src/main/res/drawable/hernet_launcher_icon.xml")
icon.parent.mkdir(parents=True, exist_ok=True)
icon.write_text("""<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path android:fillColor="#0A3C55" android:pathData="M0,0h108v108h-108z" />
    <path
        android:fillColor="#00000000"
        android:strokeColor="#FFFFFF"
        android:strokeWidth="5"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:pathData="M54,13 L87,25 L84,54 C81,75 68,89 54,97 C40,89 27,75 24,54 L21,25 Z" />
    <path
        android:fillColor="#00000000"
        android:strokeColor="#FFFFFF"
        android:strokeWidth="5"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:pathData="M39,54 L49,64 L70,43" />
</vector>
""")
print("HER-NET app label and shield-check launcher icon configured.")
