# Ekko Feed Time

A SwiftUI iPhone app for Ekko and his moon companion Zippy. Open `Ekko.xcodeproj`, select the Ekko scheme and run on an iOS 17 or newer simulator. To run on an iPhone, select your signing team and a unique bundle identifier.

<p>
<img src="Previews/Home.png" width="220" alt="Ekko with Zippy in the top left">
<img src="Previews/Feeding.png" width="220" alt="Ekko at the plate">
<img src="Previews/Settings.png" width="220" alt="Time, rotations, notifications and sound settings">
</p>

Tap Ekko’s ears, nose or cheeks to play his soft call, chirp or double meow. The mouth animation follows the loudness of each recording, including while muted. Tap Zippy to bounce the moon and cycle through a snack, a nap, a sneeze, bubble gum and a butterfly. These five animations also play occasionally while idle. Reduce Motion disables the idle tricks. The sound toggle controls in-app effects. Notification sound follows iOS notification settings.

## The feeder

The app controls an ESP32 running the `cat_feeder` sketch over local Wi-Fi.

- **Connecting:** while open, the app looks for the feeder at `servo.local`, its last known home address and `192.168.4.1`. If none answers, it joins the feeder’s own “Servo” Wi-Fi, and leaves it when the app closes. That needs the password, entered once in Settings and kept in the Keychain. Don’t commit it. iOS asks before joining.
- **Signing:** joining Wi-Fi uses the Hotspot capability, which needs a paid Apple Developer account. Without one, clear Code Signing Entitlements in Build Settings. The app still works on shared Wi-Fi.
- **Feeding:** each feed has a number and the feeder ignores repeats, so a lost reply can’t feed twice. The app says it finished only after the feeder reports that number done. The feeder knows that it turned, not that food came out.
- **Daily feed:** the feeder stores the time and runs it, so the phone can be anywhere. The app sends the clock and next daylight saving change each time it connects. On home Wi-Fi with internet the feeder also sets its own clock. After a power cut without that, open the app once. A time missed while the power is off is skipped.
- **Settings:** the feeder’s saved rotations (1 to 6) and daily time win over the app’s, unless they were just changed in the app.
- **Notifications:** sent when a feed started from the app finishes. Daily feeds show under Last fed in Settings.

A badge appears at the top of the home screen when the feeder isn’t ready. Tap it to see why.

## Tests

Run Product → Test in Xcode on a simulator. The UI test checks the home screen, feed interaction, settings and rotation persistence against a pretend feeder (`-simulateFeeder YES`, debug builds only), so it never turns the real one. Notification banners are suppressed for the test process. Verify alerts separately with notifications enabled.

The project includes the four original background designs. Only Breakfast-Club.png is bundled. The app icon and moon are in Ekko/Assets.xcassets. Audio effects are local WAV files.
