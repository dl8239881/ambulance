# PSCore EMS

PSCore EMS CAD for iPhone. The desk opens on Geraldton, Western Australia.

The home-screen name is **PSCore EMS**. The Xcode product is `PSCoreEMS`. The bundle id is `app.pscore.ems` (widget `app.pscore.ems.widget`). That id is separate from `com.motosol.pscore`.

Tabs are Dispatch, Radio, Search, Reports, and Tools. Radio tones are synthesized in the app.

## Play

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
xcodegen generate
open PSCoreEMS.xcodeproj
```

Deployment target is iOS 16.2. Search a city, or tap a shortcut such as Perth. Station 1 and MEDIC 1 are placed for you. Calls appear at real places. Triage the priority, assign a unit, and follow it through dispatched, en route, on scene, transport, returning, resolved, and archived.

Dispatch shows the Geraldton map, incident counts, and incident cards. Radio keeps the log, push-to-talk, and panic tone. Search is the local registry. Reports and Tools cover event reporting, roles, the protocol library, and settings.

Time on the desk can run faster than the wall clock. Use 1×, 2×, 4×, or Pause from Settings. Save and Load keep a shift in Application Support on the device.

## What the simulation uses

- Cities: `CLGeocoder`, with `MKLocalSearch` if geocoding returns nothing.
- Hospitals and call locations: `MKLocalSearch`.
- Roads: `MKDirections` driving routes. Requests are spaced about a second apart and cached on disk. If routing fails, the unit uses a slow straight estimate and the radio says so.
- Code 2 pace matches Apple's expected travel time for that drive. Code 1 is faster (about 1.42×, and a bit more with a vehicle fit-out), capped at 130 km/h, and the pin flashes red and blue. The path is still the road geometry.
- Map attribution is the Apple Maps logo drawn by MapKit. Map style (muted, standard, satellite, hybrid) is a local override.

## Unsigned IPA

[`.github/workflows/unsigned-ipa.yml`](.github/workflows/unsigned-ipa.yml) runs on a macOS runner: `xcodegen generate`, then `xcodebuild` with `CODE_SIGNING_ALLOWED=NO`, then a `Payload` zip uploaded as `PSCoreEMS-unsigned.ipa` for sideloading tools such as appdb.

This machine does not have Xcode, so that workflow is the first compile. The job runs on pushes to `main`, `master`, and `cursor/pscore-ems-theme-f12b`, and from `workflow_dispatch`.

An IPA is a zip. Safari sometimes saves it as `.zip`. Rename it back to `.ipa` before importing it into AppDB. Sign it there with the free Apple ID and install it on the phone. A free sideload expires (often after about 7 days) and has to be installed again.

## CarPlay, widgets, haptics, sound, and the extras a free sideload cannot turn on

- **Vehicle display** is the large in-app board for monitoring and dispatch, including push-to-talk and the panic tone. The sounds are synthesized in the app. They are not recordings of any manufacturer's tones.
- **CarPlay** lists incidents and units, keys a status check, and includes a map template with a button that cycles the phone's map style. iOS only starts that scene after Apple grants the CarPlay entitlement and the app is signed with it. `MetroDispatch/Resources/MetroDispatch.entitlements` is in the repo and is **not** applied by the unsigned build. An unsigned or appdb-signed IPA will not appear on a car's CarPlay screen. The phone app does not need that scene, so it still launches.
- **Live Activity and home-screen widget** read a snapshot. Sharing that snapshot with the widget needs the App Group in the entitlements files, which an unsigned build does not activate. The widget may be missing from a sideloaded IPA, or it may show an empty board. The in-app live banner updates while the app is open. Live Activity requests are ignored if iOS refuses them. `NSSupportsLiveActivitiesFrequentUpdates` is set so a properly signed build can refresh often; this unsigned build just updates the activity from the foreground when iOS allows it.
- **Siri** “Create an incident in PSCore EMS” is an App Shortcut. Free sideloads often never register it. **New incident** on Dispatch does the same thing in the app.
- **Remote push** is listed in background modes and is not implemented. There is no server and no push entitlement. Nothing will arrive. Local notifications still work if you allow them in Settings.
- **Background refresh and processing** are registered. iOS may never run them on a free sideload. The app saves when you leave it, and it does not keep running after iOS suspends the process.
- **Audio** background mode is declared so short tones can finish. The session stays ambient, so the app does not hold the speaker after a tone ends.
- **Location** is optional. Settings can show your position on the map after you allow when-in-use access. Background location updates are not turned on.
- **Haptics** use UIKit feedback generators. They need a physical iPhone; the Simulator does not vibrate.
- **Alerts** are local notifications. Turn them on from Settings. Leaving the app sends one notification for the current board if alerts are allowed.

## Other limits

- Apple's expected travel time is not a posted speed-limit database. Code 2 follows that ETA. Code 1 shortens it. Units do not leave the routed road except on the straight-line fallback.
- Public MapKit services can fail or return few hospitals and places. A city with thin data gets fewer calls.
- One driving request is sent about once a second. A burst of assignments queues behind that.
- The unsigned IPA is not an App Store build. A sideload tool has to sign it with your Apple ID. App extensions inside an unsigned archive are the part most likely to be dropped.
