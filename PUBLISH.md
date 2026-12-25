# Caravan Dash — Play Store Publish Guide

What's done in code (this branch):
- Release signing config wired — reads `android/key.properties` (gitignored), falls back to debug if absent.
- Release build hardened: `isMinifyEnabled`, `isShrinkResources`, ProGuard keep-rules for Flutter.
- App display name = "Caravan Dash"; applicationId `in.co.thevibecoder.kafilarun` (permanent — app exists in Play Console).

## What I CANNOT do for you (human-only)
1. **Play Console account** — $25 one-time, your Google login. https://play.google.com/console
2. **Keystore** — safety classifier blocks me from generating signing credentials.
3. **Upload / store listing / payment** — done in your Play Console.

---

## Step 1 — Generate upload keystore (you run this)
```
keytool -genkeypair -v -keystore ~/kafila-upload.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload -dname "CN=Caravan Dash, O=Caravan Dash, C=IN"
```
Pick a strong password, **save it in a password manager** (lost upload key = Play App Signing reset, slow).

## Step 2 — Create key.properties (gitignored — never commit)
`android/key.properties`:
```
storePassword=<your password>
keyPassword=<your password>
keyAlias=upload
storeFile=/Users/home/kafila-upload.jks
```
Verify it's ignored: `grep key.properties android/.gitignore` (Flutter template ignores it by default — confirm).

## Step 3 — Build signed release bundle
```
cd /Users/home/Projects/kafila-run
flutter build appbundle --release
# output: build/app/outputs/bundle/release/app-release.aab
```

## Step 4 — Play Console
- Create app → package `in.co.thevibecoder.kafilarun` (not yet created).
- **Internal testing track** first → upload the AAB → test on your device.
- Store listing: title, short + full description, 2+ phone screenshots, 512×512 icon, 1024×500 feature graphic.
- Content rating questionnaire, data-safety form, target audience.
- Privacy policy URL (required — host a simple page; app collects no personal data so it's short).
- Promote Internal → Closed → Production.

---

## BEFORE you ship — quality blockers (Google rejects low-effort apps)
The game is currently a **bare core loop with emoji graphics**. Recommend polishing first, or it risks rejection / 1-star reviews:
1. **Real app icon** — currently the default Flutter icon. Need original 512px art (use `flutter_launcher_icons`).
2. **Original sprite art** — replace emoji/boxes with proper drawn art (keep it original — no Subway Surfers / Jantar Mantar Chalo assets).
3. **Sound + haptics** — runners live on game-feel.
4. **Coins / power-ups / progression** — one mechanic is thin for a store listing.
5. **High-score persistence** (`shared_preferences`) across sessions.
6. **Pause + settings** (mute, etc).

## Monetization (if earning is the goal)
- **AdMob** (`google_mobile_ads`) — banner + rewarded "continue run" ad. Standard for free runners.
- **IAP** (`in_app_purchase`) — remove-ads one-time unlock, cosmetic skins.
- Use Play Billing / AdMob — NOT Stripe (policy violation for in-app digital goods).
