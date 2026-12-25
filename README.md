# Caravan Dash

An original 3-lane endless runner built with Flutter + Flame. Swipe left/right
to change lanes, swipe up to jump over low barricades.

## Development

```sh
flutter pub get
flutter run
flutter test
```

## Android release (Google Play)

Application ID: `in.co.thevibecoder.kafilarun` — permanent once uploaded, do not change.

1. Create an upload keystore once and keep it (and its passwords) safe outside the repo:

   ```sh
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `android/key.properties` (git-ignored):

   ```properties
   storePassword=<password>
   keyPassword=<password>
   keyAlias=upload
   storeFile=/Users/<you>/upload-keystore.jks
   ```

3. Bump `version:` in `pubspec.yaml` (the `+N` build number must increase on every upload), then:

   ```sh
   flutter build appbundle --release
   ```

   Upload `build/app/outputs/bundle/release/app-release.aab`.

Without `key.properties` the release build falls back to debug signing so
`flutter run --release` works locally — Play rejects those bundles.

## Icons

Source art is in `assets/icon/` (`icon.svg`, adaptive `icon_foreground.svg`).
`play_store_512.png` is the Play listing icon. After editing the SVGs:

```sh
rsvg-convert -w 1024 -h 1024 assets/icon/icon.svg -o assets/icon/icon.png
rsvg-convert -w 1024 -h 1024 assets/icon/icon_foreground.svg -o assets/icon/icon_foreground.png
dart run flutter_launcher_icons
```
