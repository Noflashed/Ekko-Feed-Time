# Ekko Feed Time

A SwiftUI iPhone app for Ekko and his moon companion Zippy. Open `Ekko.xcodeproj`, select the Ekko scheme and run on an iOS 17 or newer simulator. To run on an iPhone, select your signing team and a unique bundle identifier.

<p>
<img src="Previews/Home.png" width="220" alt="Ekko with Zippy in the top left">
<img src="Previews/Feeding.png" width="220" alt="Ekko at the plate">
<img src="Previews/Settings.png" width="220" alt="Time, rotations, notifications and sound settings">
</p>

Tap Ekko’s ears, nose or cheeks to play his soft call, chirp or double meow. The mouth animation follows the loudness of each recording, including while muted. Tap Zippy to bounce the moon and cycle through a snack, a nap, a sneeze, bubble gum and a butterfly. These five animations also play occasionally while idle. Reduce Motion disables the idle tricks. The sound toggle controls in-app effects. Notification sound follows iOS notification settings.

## Connecting the feeder

The current three-second local cycle operates without hardware. It cannot dispense food or verify delivery.

- Replace `Feeder.run(_:)` in `Ekko/Feeding.swift` with your hardware command. Pass the rotation count and a unique cycle ID. Return only on confirmed completion. Throw on failure or timeout. Check the actual supported rotation range before connecting a motor.
- Both the button and foreground daily schedule call `Meals.begin(_:)`. A running cycle blocks overlapping requests. After success, `FeedAlerts.completed(_:)` sends a local notification if enabled. Update the in-app wording after connecting a real device.
- The daily check runs only while the app is active, once per local calendar day during the selected minute. It skips missed minutes. For unattended dispensing, put the schedule on the feeder or server, disable the foreground scheduler, and send an APNs push after the feeder confirms completion. Use the same cycle ID to avoid duplicate notifications. Sync the notification preference with that service.
- Enable Notifications in Settings and grant iOS permission. The screenshots in Previews show manual and scheduled completion banners.

## Tests

Run Product → Test in Xcode on a simulator. The UI test checks the home screen, feed interaction, settings and rotation persistence. Notification banners are suppressed for the test process. Verify alerts separately with notifications enabled and the app active at the selected minute.

The project includes the four original background designs. Only Breakfast-Club.png is bundled. The app icon and moon are in Ekko/Assets.xcassets. Audio effects are local WAV files.
