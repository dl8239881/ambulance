# Metro Ambulance Dispatch

A fictional ambulance dispatch game for iPhone. Search any real town, watch it on Apple Maps, and send crews along real roads.

Metro Ambulance Dispatch is a game. It is not a real emergency service and is not affiliated with any ambulance service, government agency, or equipment manufacturer.

## Play

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
xcodegen generate
open MetroDispatch.xcodeproj
```

Deployment target is iOS 16.2. Search a city, or tap a shortcut such as Perth. Station 1 and MEDIC 1 are placed for you. Calls appear at real places. Triage the priority, assign a unit, and follow it through on scene, transport, hospital, and clear.

Game time runs faster than the wall clock. Use 1×, 2×, 4×, or Pause. Save and Load keep a shift in Application Support on the device.

## What the simulation uses

- Cities: `CLGeocoder`, with `MKLocalSearch` if geocoding returns nothing.
- Hospitals and call locations: `MKLocalSearch`.
- Roads: `MKDirections` driving routes. Requests are spaced about a second apart and cached on disk. If routing fails, the unit uses a slow straight estimate and the radio says so.
- Code 2 pace matches Apple's expected travel time for that drive. Code 1 is faster (about 1.42×, and a bit more with a vehicle fit-out), capped at 130 km/h, and the pin flashes red and blue. The path is still the road geometry.
- Map attribution is the Apple Maps logo drawn by MapKit.

## Unsigned IPA

[`.github/workflows/unsigned-ipa.yml`](.github/workflows/unsigned-ipa.yml) runs on a macOS runner: `xcodegen generate`, then `xcodebuild` with `CODE_SIGNING_ALLOWED=NO`, then a `Payload` zip uploaded as `MetroDispatch-unsigned.ipa` for sideloading tools such as appdb.

This machine does not have Xcode, so that workflow is the first compile.

## CarPlay, widgets, haptics, sound

- **Vehicle display** is the large in-app board for monitoring and dispatch, including a push-to-talk button. The radio chirp is synthesized in the app. It is not a recording of any manufacturer's tone.
- **CarPlay** scene lists calls, units, and a status check, and sends assign commands into the game. iOS only starts that scene after Apple grants the CarPlay entitlement and the app is signed with it. `MetroDispatch/Resources/MetroDispatch.entitlements` is in the repo and is **not** applied by the unsigned build. An unsigned or appdb-signed IPA will not appear on a car's CarPlay screen.
- **Live Activity and home-screen widget** read a snapshot. Sharing that snapshot with the widget needs the App Group in the entitlements files, which an unsigned build does not activate. The widget may be missing from a sideloaded IPA. The in-app live banner updates while the game is open.
- **Haptics** use UIKit feedback generators. They need a physical iPhone; the Simulator does not vibrate.
- **Alerts** are local notifications. Turn them on from Fleet. iOS suspends the process in the background, so the simulation does not keep running after the app is frozen. Leaving the app sends one notification for the current board if alerts are allowed.

## Other limits

- Apple's expected travel time is not a posted speed-limit database. Code 2 follows that ETA. Code 1 shortens it. Units do not leave the routed road except on the straight-line fallback.
- Public MapKit services can fail or return few hospitals and places. A city with thin data gets fewer calls.
- One driving request is sent about once a second. A burst of assignments queues behind that.
- The unsigned IPA is not an App Store build. A sideload tool has to sign it with your Apple ID. App extensions inside an unsigned archive are the part most likely to be dropped.
