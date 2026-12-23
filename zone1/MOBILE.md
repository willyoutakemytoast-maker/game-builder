# Android version (branch `android`)

`main` is the Windows game. `android` is the same game plus what a phone
needs. Game changes are made on `main` and exported to Windows from there;
the Android version gets them when they are merged in ("add to mobile").

## What the android branch adds

- `mobile/touch_controls.gd` (autoload `TouchControls`): a floating thumb-stick
  on the left, ATK / SP / SUP on the right and a back button (II) top right.
  Each touch presses the same keys the keyboard does (the keys in
  `controls.gd`), so the game, menus and fail screen need no touch code.
  The controls show only on touch screens (or with `-- --touch` for testing).
  Android's own back button / gesture works like Esc instead of quitting.
- The HUD hides the keyboard hints (J, F2) while the touch controls are on.
- Project settings: landscape (either way up), ETC2/ASTC textures, the
  Compatibility renderer on mobile, back button does not quit.
- `export_presets.cfg`: an "Android" preset (arm64, package
  `com.clubtartarus.game`, fullscreen).
- `mobile_check.gd`: the stick, buttons and back button drive the game.

## "Add to mobile"

Merge the latest `main` into `android`, run every check (including
`mobile_check.gd`), push `android`. `main` is never changed by this.

## Building the APK

**In the cloud workspace (how the builds are made now):** the Google SDK
download is blocked there, so a minimal SDK is put together from Ubuntu's own
packages (`apt-get install apksigner adb zipalign`) in `/home/claude/android-sdk`:
`platform-tools/adb`, `build-tools/36.1.0/{apksigner,zipalign}` (links to
/usr/bin) and an empty `platforms/android-36` (only full source builds use it;
this preset installs the ready-made template). Godot's editor settings point
`export/android/android_sdk_path` there and `java_sdk_path` at
`/usr/lib/jvm/java-21-openjdk-amd64`. Then:

    godot --headless --path . --export-debug "Android" ../build/ClubTartarus.apk

It is signed with Godot's debug key, which is fine for testers. A Play Store
release needs your own key (Project > Export > Android > Keystore > Release).

**On your laptop instead:** install Android Studio (SDK platform-tools and
build-tools) and a JDK 17+, set both paths in Editor > Editor Settings >
Export > Android, then Project > Export > Android > Export Project.

## Installing on a phone

Copy `ClubTartarus.apk` to the phone, open it, and allow "install unknown
apps" for the app you opened it with (Files, Chrome, Drive...). Or from a
computer: `adb install ClubTartarus.apk`. Needs a 64-bit (arm64) phone, which
covers nearly every Android phone from the last several years.
