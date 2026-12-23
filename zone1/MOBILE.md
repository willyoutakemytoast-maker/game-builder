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

Godot needs the Android SDK to build an APK. It can't be downloaded in the
cloud workspace right now (dl.google.com is not on its allowed hosts), so
either:

1. **On your laptop:** install Android Studio (or the Android command-line
   tools) with the SDK *platform-tools* and *build-tools*, and a JDK 17. In
   Godot: Editor > Editor Settings > Export > Android, set *Android SDK Path*
   and *Java SDK Path*. Then Project > Export > Android > Export Project
   (debug is fine for testing). Godot makes a debug signing key itself.
   Copy the APK to the phone and open it (allow installing unknown apps), or
   `adb install ClubTartarus.apk`.
2. **In the cloud:** allow `dl.google.com` (claude.ai Settings > Capabilities,
   or your admin), and the APK can be built here like the Windows zip.

A release for the Play Store needs your own signing key (Project > Export >
Android > Keystore > Release); a debug APK is enough for testers.
