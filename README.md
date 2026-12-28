# Daily Verse (working name) — version 1, part 1

A new Quran verse on your Android lock screen every day, in English, Bangla, Hindi or Urdu, with optional Arabic.

**Part 1:** Today screen with a live wallpaper preview, automatic daily lock screen change, 4 languages + Arabic toggle, favorites and pinning, Pattern and Minimal styles, lock / home / both.
**Part 2a (new):** your own photo as the background, and an editor (the tune button on Today, or Settings → Style, photo and text position) to drag the verse up or down, pick Top / Middle / Bottom, align left / centre / right, change text size, and darken the photo so text stays readable.
**Part 2b (new):** Prayer tab with today's five prayers by GPS or chosen city, next prayer with countdown, Hijri date, calculation method, Hanafi/Shafi'i Asr, minute adjustments. Today shows the next prayer.
**Part 2c (new):** richer Prayer tab (start–end times, progress ring with live countdown, sunrise/sunset, Bangla date, forbidden times, midnight and Tahajjud, monthly timetable), area name for current location, and notifications: daily verse at a chosen time and a reminder for each prayer (bell icons on the Prayer tab).
**Part 2d (new):** welcome flow on first launch (language → prayer location → notifications), and the whole app in English, Bangla, Hindi or Urdu (Urdu is right-to-left; Bangla uses Bangla digits).
**Part 2e (new):** 8 drawn background themes (Emerald, Night sky, Twilight, Desert, Ocean, Rose, Golden dawn, Forest) plus Minimal, a thumbnail picker in the editor, your own photo kept while trying themes, and a photo-pack folder (`assets/backgrounds/`, see the README inside) with credits in About.
**Part 3 (new):** ads and Premium.
- Free users see a small banner (Google TEST ads for now). Premium removes ads and unlocks all themes and photos, plus moving and styling the verse.
- Premium screen in Settings, with Monthly / Yearly / Lifetime plans from Google Play, and Restore purchases.
- Debug builds have a "Developer: unlock Premium" switch on the Premium screen for testing.

**Share as image (new):** share button on Today and on each favorite; story (9:16) or square (1:1) image in your current style, with the app name at the bottom. Set `appName` and `appLink` in `lib/screens/share_screen.dart` once the name and Play Store link exist.

**Qibla compass (new):** Prayer tab → Qibla direction. Tilt-compensated compass; vibrates when you face the Qibla.

**Jumu'ah (new):** Friday reminder (Surah Al-Kahf and salawat) at a chosen time, on by default at 10:00 AM; Dhuhr shows as Jumu'ah on Fridays.

## Before publishing: replace the test IDs
1. AdMob app ID: `packages/lock_wallpaper/android/src/main/AndroidManifest.xml`
2. Banner ad unit ID: `lib/premium/ads.dart`
3. In AdMob → Blocking controls, block gambling, alcohol, dating and similar categories.
4. In Play Console → Monetize, create products with these IDs: `premium_monthly` and `premium_yearly` (subscriptions), `premium_lifetime` (one-time).

## One-time Android setup for notifications

The notifications library needs "core library desugaring" switched on in `android/app/build.gradle.kts`. Send that file in the chat and Claude will return the edited version, or add:

- inside `compileOptions { }`: `isCoreLibraryDesugaringEnabled = true` (and Java version 17)
- inside `defaultConfig { }`: `multiDexEnabled = true`
- at the end of the file:

```
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

## Updating from an earlier part

Copy everything from this zip's `ayah_lock` folder into your existing project folder and choose **Replace**. Your `android` folder stays as it is. Then run `flutter pub get` and `flutter run`.

## Run it for the first time

1. Install Flutter and the Android tools (see the steps we went through in chat). Check with `flutter doctor`.
2. Unzip this folder somewhere simple, e.g. `C:\dev\ayah_lock`.
3. Open a terminal **inside that folder** and run this once. It adds the Android project files and keeps the code that is already here:

   ```
   flutter create --org com.ayahlock --project-name ayah_lock --platforms android .
   ```

4. Get the packages:

   ```
   flutter pub get
   ```

5. Plug in your phone (USB debugging on), then:

   ```
   flutter run
   ```

   The first build can take 5–10 minutes. After that, press `r` in the terminal to reload changes in a second.

6. Optional: run the tests with `flutter test`.

## Preview in Chrome (no phone needed)

Good for checking screens and design. Setting the real lock screen only works on a phone.

```
flutter create --platforms web .
flutter run -d chrome
```

Press `r` in the terminal after a code change to reload.

## How to check it works

- **Today tab:** you should see the wallpaper preview. Tap **Set as lock screen**, then lock your phone.
- **Settings:** switch the language to Bangla, or the style to Minimal; the preview and the lock screen update.
- **Daily change:** the app checks every 2 hours and changes the wallpaper once the date changes. To test quickly, change your phone's date to tomorrow, then open and close the app.
- Some phone brands (Xiaomi, Oppo, Vivo, Samsung) stop background apps to save battery. If the wallpaper doesn't change by itself, allow the app to run in the background in the phone's battery settings.

## If something goes wrong

Copy the full error from the terminal and paste it in our chat. Common ones:

- **Gradle or Kotlin version errors:** usually fixed by `flutter upgrade`, then `flutter pub upgrade --major-versions`.
- **`flutter` not found:** reopen the terminal, or Flutter isn't on PATH yet.

## Project layout

- `assets/verses.json` — the 166 curated verses in Arabic, English, Bangla, Hindi, Urdu (QuranEnc and Tanzil texts, credited in Settings → About)
- `lib/data/` — verse list and saved settings
- `lib/wallpaper/renderer.dart` — draws the wallpaper image
- `lib/wallpaper/service.dart` — sets the wallpaper and the daily background job
- `lib/screens/` — Today, Favorites, Settings
- `packages/lock_wallpaper/` — the small Android (Kotlin) piece that sets the wallpaper
