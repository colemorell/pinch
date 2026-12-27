<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.png">
    <img src="assets/logo-light.png" alt="Pinch" width="300">
  </picture>
</p>

<p align="center">Turn your music up or down by turning your wrist, with your Apple Watch.</p>

<p align="center"><a href="https://apps.apple.com/us/app/pinch-watch-volume-control/id6753912210">Download on the App Store</a></p>

<p align="center">
  <img src="assets/screenshots/home.jpg" alt="Home screen with music controls" width="30%">
  <img src="assets/screenshots/settings.jpg" alt="Shake sensitivity and shake type settings" width="30%">
  <img src="assets/screenshots/action-button.jpg" alt="Action Button setup" width="30%">
</p>

## The story

I was walking to class at Chapman with my hands full, and I wanted to turn up my music. So I made Pinch. It was a very early project, and it got me really into building things.

## How it works

1. Open Pinch on your watch and shake your wrist twice.
2. Turn your wrist like a volume knob.
3. Hold still to set it.

It works with Apple Music. You calibrate it once so it learns how far your wrist turns, and you can change the shake sensitivity or switch to a triple shake.

## What's inside

| Folder | What it is |
| --- | --- |
| [`Pinch Watch OS/`](Pinch%20Watch%20OS) | Watch app: shake detection, calibration and volume |
| [`Pinch iOS/`](Pinch%20iOS) | iPhone app: music controls, settings and tutorial |

Built with SwiftUI, Core Motion, WatchConnectivity and MediaPlayer.

## Run it

1. Open `Pinch.xcodeproj` in Xcode.
2. Set your team and bundle ID under Signing & Capabilities for both targets.
3. Run it on an iPhone with a paired Apple Watch. The simulator has no motion sensors.

The App Store version uses the Gotham font. This one uses the system font.

## License

Source-available, not open source. You can read it, run it and learn from it, but not redistribute it or use it commercially. See [LICENSE](LICENSE).
