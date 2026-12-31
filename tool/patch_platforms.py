"""Applies medfolio's web metadata and Android release signing after `flutter create`."""
import json, pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent

# ---- web: title, description, manifest ----
idx = root / "web/index.html"
if idx.exists():
    h = idx.read_text()
    h = re.sub(r"<title>.*?</title>", "<title>medfolio</title>", h, flags=re.S)
    h = re.sub(r'<meta name="description" content="[^"]*">',
               '<meta name="description" content="Track your blood reports over time, with AI explanations of what changed and how to improve.">', h)
    h = re.sub(r'<meta name="apple-mobile-web-app-title" content="[^"]*">',
               '<meta name="apple-mobile-web-app-title" content="medfolio">', h)
    idx.write_text(h)
man = root / "web/manifest.json"
if man.exists():
    m = json.loads(man.read_text())
    m.update({"name": "medfolio", "short_name": "medfolio",
              "description": "Track your blood reports with AI explanations.",
              "background_color": "#00a86b", "theme_color": "#00a86b"})
    man.write_text(json.dumps(m, indent=2))

# ---- android: release signing from android/key.properties when present ----
for name in ("build.gradle.kts", "build.gradle"):
    g = root / "android/app" / name
    if not g.exists():
        continue
    s = g.read_text()
    if "key.properties" in s:
        break
    if name.endswith(".kts"):
        head = ('import java.util.Properties\nimport java.io.FileInputStream\n\n'
                'val keystoreProperties = Properties()\n'
                'val keystorePropertiesFile = rootProject.file("key.properties")\n'
                'if (keystorePropertiesFile.exists()) { keystoreProperties.load(FileInputStream(keystorePropertiesFile)) }\n\n')
        s = re.sub(r"^(plugins\s*\{)", head + r"\1", s, count=1, flags=re.M)
        signing = ('    signingConfigs {\n        create("release") {\n'
                   '            if (keystorePropertiesFile.exists()) {\n'
                   '                keyAlias = keystoreProperties["keyAlias"] as String\n'
                   '                keyPassword = keystoreProperties["keyPassword"] as String\n'
                   '                storeFile = file(keystoreProperties["storeFile"] as String)\n'
                   '                storePassword = keystoreProperties["storePassword"] as String\n'
                   '            }\n        }\n    }\n\n    buildTypes {')
        s = s.replace("    buildTypes {", signing, 1)
        s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                      'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', 1)
    else:
        head = ("def keystoreProperties = new Properties()\n"
                "def keystorePropertiesFile = rootProject.file('key.properties')\n"
                "if (keystorePropertiesFile.exists()) { keystoreProperties.load(new FileInputStream(keystorePropertiesFile)) }\n\n")
        s = re.sub(r"^(android\s*\{)", head + r"\1", s, count=1, flags=re.M)
        signing = ("    signingConfigs {\n        release {\n"
                   "            if (keystorePropertiesFile.exists()) {\n"
                   "                keyAlias keystoreProperties['keyAlias']\n"
                   "                keyPassword keystoreProperties['keyPassword']\n"
                   "                storeFile file(keystoreProperties['storeFile'])\n"
                   "                storePassword keystoreProperties['storePassword']\n"
                   "            }\n        }\n    }\n\n    buildTypes {")
        s = s.replace("    buildTypes {", signing, 1)
        s = s.replace("signingConfig signingConfigs.debug",
                      "signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug", 1)
    g.write_text(s)
    print(f"Patched {name} for release signing")
    break

# ---- android: app lock (local_auth) needs a FragmentActivity ----
for act in (root / "android/app/src/main").rglob("MainActivity.*"):
    t = act.read_text()
    if "FlutterFragmentActivity" in t:
        continue
    t = t.replace("io.flutter.embedding.android.FlutterActivity", "io.flutter.embedding.android.FlutterFragmentActivity")
    t = re.sub(r"\bFlutterActivity\(\)", "FlutterFragmentActivity()", t)  # Kotlin
    t = re.sub(r"extends FlutterActivity\b", "extends FlutterFragmentActivity", t)  # Java
    act.write_text(t)
    print(f"Patched {act.name} to FlutterFragmentActivity for app lock")
