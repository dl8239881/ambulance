# PSCore EMS

A fictional ambulance dispatch game for iPhone. Search any real town, watch it on Apple Maps, and send crews along real roads.

The home-screen name is **PSCore EMS**. The Xcode product is `PSCoreEMS`. The bundle id is `app.pscore.ems` (widget `app.pscore.ems.widget`). That id is separate from the owner's other app (`com.motosol.pscore`).

Metro Ambulance Dispatch is a game. It is not a real emergency service and is not affiliated with any ambulance service, government agency, or equipment manufacturer.

PSCore EMS is that same game, reskinned. It is not a real emergency service, not a Motorola product, and not affiliated with any public-safety agency or equipment manufacturer. Do not use it for an emergency. Radio tones in the app are synthesized. No manufacturer audio is included.

## Play

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
xcodegen generate
open PSCoreEMS.xcodeproj
```

Deployment target is iOS 16.2. Search a city, or tap a shortcut such as Perth. Station 1 and MEDIC 1 are placed for you. Calls appear at real places. Triage the priority, assign a unit, and follow it through dispatched, en route, on scene, transport, returning, resolved, and archived.

The desk tabs are Incidents, Units, Dispatch, Map, Alerts, and Settings. Dispatch has the radio log, call history, a hold-to-talk button, and a panic tone. Alerts lists fictional audio feeds (with the time they were last updated) and fictional contacts. Those contacts are not real numbers.

Game time runs faster than the wall clock. Use 1×, 2×, 4×, or Pause. Save and Load keep a shift in Application Support on the device.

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
- **Live Activity and home-screen widget** read a snapshot. Sharing that snapshot with the widget needs the App Group in the entitlements files, which an unsigned build does not activate. The widget may be missing from a sideloaded IPA, or it may show an empty board. The in-app live banner updates while the game is open. Live Activity requests are ignored if iOS refuses them. `NSSupportsLiveActivitiesFrequentUpdates` is set so a properly signed build can refresh often; this unsigned build just updates the activity from the foreground when iOS allows it.
- **Siri** “Create an incident in PSCore EMS” is an App Shortcut. Free sideloads often never register it. The Incidents tab has **New incident**, which does the same thing inside the game.
- **Remote push** is listed in background modes and is not implemented. There is no server and no push entitlement. Nothing will arrive. Local notifications still work if you allow them in Settings.
- **Background refresh and processing** are registered. iOS may never run them on a free sideload. The game saves when you leave it, and it does not keep simulating after iOS suspends the process.
- **Audio** background mode is declared so short tones can finish. The session stays ambient, so the app does not hold the speaker after a tone ends.
- **Location** is optional. Settings can show your position on the map after you allow when-in-use access. Background location updates are not turned on.
- **Haptics** use UIKit feedback generators. They need a physical iPhone; the Simulator does not vibrate.
- **Alerts** are local notifications. Turn them on from Settings. Leaving the app sends one notification for the current board if alerts are allowed.

## Other limits

- Apple's expected travel time is not a posted speed-limit database. Code 2 follows that ETA. Code 1 shortens it. Units do not leave the routed road except on the straight-line fallback.
- Public MapKit services can fail or return few hospitals and places. A city with thin data gets fewer calls.
- One driving request is sent about once a second. A burst of assignments queues behind that.
- The unsigned IPA is not an App Store build. A sideload tool has to sign it with your Apple ID. App extensions inside an unsigned archive are the part most likely to be dropped.
