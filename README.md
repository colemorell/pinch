# Pinch

Control Apple Music from your Apple Watch with wrist motion — no buttons, screens, or voice.

Pinch is a SwiftUI iOS + watchOS app that turns the Apple Watch's motion sensors into a
gesture-based music remote. Shake your wrist to bring up volume control, tilt to adjust the
level like turning a volume knob, and pinch to confirm. The iOS companion app handles Apple
Music playback, now-playing info, and calibration.

## Features

- **Motion gestures** — double/triple-shake detection to activate, wrist-tilt to set volume,
  pinch and steady-hold to confirm (`CoreMotion`).
- **Watch ↔ iPhone sync** — playback commands, now-playing metadata, and artwork stream over
  `WatchConnectivity`.
- **Apple Music control** — play/pause, skip, scrub, and system volume via `MediaPlayer`.
- **Per-user calibration** — a guided flow on the watch maps each person's natural wrist
  range to a volume scale.
- **Companion iOS app** — now-playing UI, calibration status, settings (shake sensitivity /
  type), and an onboarding tutorial.

## Project structure

| Path | Description |
|------|-------------|
| `Pinch iOS/` | iPhone app: home/now-playing UI, tutorial, settings, `WCSession` handler |
| `Pinch Watch OS/` | watchOS app: gesture detection, calibration, volume overlay |
| `Pinch.xcodeproj` | Xcode project (iOS + watchOS targets) |

## Building

1. Open `Pinch.xcodeproj` in Xcode.
2. Select your team under **Signing & Capabilities** for both the iOS and watchOS targets
   (the project ships with signing left blank and a placeholder bundle ID,
   `com.example.pinch`).
3. Run on a paired iPhone + Apple Watch. The motion gestures require physical devices —
   the simulator has no motion sensors.

## Notes

The UI originally used the commercial Gotham typeface; this open-source version falls back
to the system font (SF Pro) so the project is free to clone and build.

## License

Source-available, **not open source**. Pinch is a shipping App Store app — the
code is published here for reference and personal tinkering only. No
redistribution, no App Store submission, and no commercial use. See
[LICENSE](LICENSE) for the full terms.
