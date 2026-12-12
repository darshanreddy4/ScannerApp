# 07 Make a new version, step by step (for beginners)

This guide takes you from "I changed the app" to "I have a file to install or upload". Follow the steps in order and copy the commands exactly. Each command goes into the **Terminal** app (on a Mac: press `Cmd + Space`, type `Terminal`, press Enter).

A few words you will meet:

| Word | What it means |
|---|---|
| **Emulator** | A pretend phone that runs on your computer |
| **APK** | An app file you can install straight onto a phone (to test or to share) |
| **AAB** | The app file you upload to Google Play (not installable on a phone) |
| **Test ads** | Ads made by Google for developers. Safe to tap. They pay nothing |
| **Real ads** | Ads that pay you. Never tap them yourself on your own phone |
| **Version number** | `0.1.0+12`: the number after `+` must go up every time you upload to Google Play |

---

## Part 1. What you need first (once per computer)

1. **Flutter**, **Android Studio** (it brings the Android tools) and **Java 17**. Full install steps are in [01 Getting started](01-getting-started.md).
2. Check everything with this command. Every Android line should have a tick:
   ```bash
   flutter doctor -v
   ```
3. Three **secret files** that are not stored in git. Without them a release build cannot be signed:

   | File | What it is |
   |---|---|
   | `/Users/<you>/upload-keystore.jks` | Your upload key. Back it up somewhere private. If you lose it Google must reset it for you |
   | `app/android/key.properties` | The password and name of that key. Copy from `key.properties.example` and fill it in |
   | `app/release.defines.json` | Your real ad unit IDs, privacy link and support email |

   Never paste these files into chat, e-mail or git.

---

## Part 2. Open the project

Every time you start work:

```bash
cd "/Users/a829033/Desktop/Scanner App"
git pull                      # get the newest code
cd app
flutter pub get               # download the packages the app uses
```

All the commands below are run from this `app` folder.

---

## Part 3. Start the emulator and run the app

### 3.1 See which emulators exist

```bash
~/Library/Android/sdk/emulator/emulator -list-avds
```

It prints names such as `Pixel_8`. If the list is empty, create one in Android Studio: **Device Manager > Create device**.

### 3.2 Start it

```bash
(nohup ~/Library/Android/sdk/emulator/emulator -avd Pixel_8 -dns-server 8.8.8.8,8.8.4.4 > /tmp/emu.log 2>&1 &)
```

- `-dns-server 8.8.8.8,8.8.4.4` is important. Without it the emulator sometimes cannot find websites, and ads show "enable data and WiFi".
- Wait about a minute until you see the phone's home screen.

### 3.3 Run the app on it

```bash
flutter devices               # shows the emulator, usually named emulator-5554
flutter run -d emulator-5554
```

While it runs, in the same Terminal window:

| Key | What it does |
|---|---|
| `r` | Show your code changes at once (hot reload) |
| `R` | Restart the app |
| `q` | Quit |

This debug run shows **test ads** and is safe to tap.

### 3.4 Stop the emulator

```bash
~/Library/Android/sdk/platform-tools/adb emu kill
```

### 3.5 If ads do not load on the emulator

- Close the emulator and start it again with the command in 3.2 (the `-dns-server` part).
- Check with: `~/Library/Android/sdk/platform-tools/adb shell ping -c 1 googleads.g.doubleclick.net`. It should answer.

---

## Part 4. Check that nothing is broken

```bash
flutter analyze                                   # finds mistakes in the code
flutter test $(ls test/*_test.dart | grep -v layout_sweep_test)   # runs all tests, takes a few minutes
```

You want to see `All tests passed!`. The layout sweep test is slow, so run it alone when you change screens:

```bash
flutter test test/layout_sweep_test.dart
```

More about tests: [02 Testing](02-testing.md).

---

## Part 5. Raise the version number

Open `app/pubspec.yaml` and find this line near the top:

```yaml
version: 0.1.0+12
```

Raise the number after the `+` by one (`+13`). Google Play refuses an upload that repeats a number.

Or do it with one command (replace 12 and 13 with the old and new numbers):

```bash
sed -i '' 's/^version: 0.1.0+12/version: 0.1.0+13/' pubspec.yaml
grep '^version' pubspec.yaml          # shows the new line
```

---

## Part 6. Make the files

**Rule: build the APK first and the AAB last.** Both builds write the same "symbols" folder, and the AAB must be the last one so its crash-reading files match.

All builds use `--obfuscate` (hides the code and makes the app smaller) and `--split-debug-info` (keeps the files that translate crash reports).

### 6.1 APK with TEST ads (to try on a phone or share with a friend)

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

No ad settings are passed, so the app uses Google's test ads and test App ID.

The file appears here:

```
app/build/app/outputs/flutter-apk/app-release.apk
```

### 6.2 APK with REAL ads (only for the final check)

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols \
  --dart-define-from-file=release.defines.json \
  -PadmobAppId=ca-app-pub-5848234357625727~8891967902
```

- `--dart-define-from-file=release.defines.json` puts your four real **ad unit IDs** (they contain a `/`) into the app.
- `-PadmobAppId=...` puts your real **App ID** (it contains a `~`) into the app.
- **Do not tap the ads** on a phone with your own account. Google can ban the AdMob account.

Same file name as 6.1 (`app-release.apk`), so rename or move the first one before building the second.

### 6.3 AAB for Google Play (real ads)

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols \
  --dart-define-from-file=release.defines.json \
  -PadmobAppId=ca-app-pub-5848234357625727~8891967902
```

The file appears here:

```
app/build/app/outputs/bundle/release/app-release.aab
```

### 6.4 AAB with test ads (closed testing only)

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

### 6.5 Smaller APKs for one phone type (optional)

```bash
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```

Most modern phones use the `arm64-v8a` file.

### 6.6 Install an APK on a phone or the emulator

Connect the phone with a USB cable and allow USB debugging, then:

```bash
~/Library/Android/sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-release.apk
```

If it says `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, remove the old copy first and try again:

```bash
~/Library/Android/sdk/platform-tools/adb uninstall com.doculoom.app
```

Or send the APK to the phone (Drive, e-mail, cable) and tap it. The phone may ask you to allow installing from that source.

---

## Part 7. Check the files are good

Use the newest build-tools folder:

```bash
TOOLS=$(ls -d ~/Library/Android/sdk/build-tools/* | tail -1)
AAB=build/app/outputs/bundle/release/app-release.aab
APK=build/app/outputs/flutter-apk/app-release.apk

jarsigner -verify $AAB | head -2                       # must say: jar verified.
$TOOLS/apksigner verify --print-certs $APK | head -3   # shows your name, so it is signed with your key
$TOOLS/aapt dump badging $APK | grep -E "package:|targetSdk"   # versionCode must be your new number
```

Check which ads are inside (a real-ads build must **not** show Google's test number `3940256099942544`):

```bash
mkdir -p /tmp/aab && unzip -q -o $AAB base/lib/arm64-v8a/libapp.so -d /tmp/aab
strings /tmp/aab/base/lib/arm64-v8a/libapp.so | grep -o "ca-app-pub-[0-9]*/[0-9]*" | sort -u
```

| Build | What you should see |
|---|---|
| Test ads | Only `ca-app-pub-3940256099942544/...` |
| Real ads | Only your own number, `ca-app-pub-5848234357625727/...` |

---

## Part 8. Save the files for this release

Keep a folder for every release. You need the crash-reading files later.

```bash
N=13                                           # your new version number
D=~/Desktop/Doculoom-release-$N
mkdir -p $D
cp build/app/outputs/bundle/release/app-release.aab $D/
cp build/app/outputs/mapping/release/mapping.txt $D/
zip -j $D/symbols.zip build/symbols/*.symbols
ls -la $D
```

You should see `app-release.aab`, `mapping.txt` and `symbols.zip`. Never delete these for a version that is live.

---

## Part 9. Save and share the code (git)

```bash
cd "/Users/a829033/Desktop/Scanner App"
git status                       # lists what you changed
git add -A
git commit -m "Version 0.1.0+13: short description of what changed"
git push origin main
```

`git status` must not list `key.properties`, `release.defines.json` or any `.jks` file. They are ignored on purpose; if one ever shows up, stop and do not commit.

---

## Part 10. Upload to Google Play

1. Open <https://play.google.com/console> and choose the app.
2. **Testing > Closed testing** (or **Production**) > **Create new release**.
3. Upload `app-release.aab`. Wait until Play shows the name and version.
4. Open the release's **deobfuscation file** box and upload `mapping.txt`.
5. Type the release notes. Keep them short, for example:
   ```
   <en-US>
   • Clearer Compare PDFs
   • Fixed saving after editing a scan
   </en-US>
   ```
6. **Save > Review release > Start rollout**.

More detail about ads and consent: [05 Build the .aab and add AdMob IDs](05-build-aab-and-ads.md).

---

## Part 11. Work on another computer

You can develop, push and build from any computer if you:

1. Install the tools from Part 1.
2. Run `git clone https://github.com/darshanreddy4/ScannerApp.git`.
3. Copy the three secret files from Part 1 to the new computer by a safe way (USB drive or password manager, never git). Open `key.properties` and fix the `storeFile=` line so it points to where `upload-keystore.jks` now is.

---

## Cheat sheet

```bash
cd "/Users/a829033/Desktop/Scanner App/app"

# start emulator
(nohup ~/Library/Android/sdk/emulator/emulator -avd Pixel_8 -dns-server 8.8.8.8,8.8.4.4 > /tmp/emu.log 2>&1 &)

# run the app on it
flutter run -d emulator-5554

# APK, test ads
flutter build apk --release --obfuscate --split-debug-info=build/symbols

# APK, real ads
flutter build apk --release --obfuscate --split-debug-info=build/symbols \
  --dart-define-from-file=release.defines.json -PadmobAppId=ca-app-pub-5848234357625727~8891967902

# AAB for Google Play, real ads (build it last)
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols \
  --dart-define-from-file=release.defines.json -PadmobAppId=ca-app-pub-5848234357625727~8891967902
```

## When something goes wrong

| What you see | What to do |
|---|---|
| `flutter: command not found` | Flutter is not installed or not on the path. See [01 Getting started](01-getting-started.md) |
| Build says `Gradle ... PKIX path building failed` | Your network inspects secure traffic. See the troubleshooting in [01 Getting started](01-getting-started.md) |
| Build seems stuck or strange | `flutter clean`, then `flutter pub get`, then build again |
| Ads say "enable data and WiFi" on the emulator | Restart the emulator with the command in 3.2 |
| Ads say that on a real phone | The phone has no internet. Turn on mobile data or WiFi |
| `jarsigner` does not say `jar verified.` | `key.properties` is missing or wrong, so the file was signed with a debug key. Fix it and build again. Google Play rejects it otherwise |
| Play says "version code already used" | Raise the number after `+` in `pubspec.yaml` and build the AAB again |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Run `adb uninstall com.doculoom.app`, then install again |
| Some tests fail only when all run together | The layout sweep test is slow. Run `flutter test test/layout_sweep_test.dart` on its own |
