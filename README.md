# Sleepbuds

An independent, experimental iOS app for controlling Bose Sleepbuds II with SwiftUI and CoreBluetooth. Not affiliated with or endorsed by Bose.

## Current status

On one pair of Sleepbuds II (firmware 11.15.1), the owner confirmed playback on both earbuds. Discovery, individual connections and playback are implemented; volume changes, stopping, the sleep timer, reconnects and other hardware/firmware versions need further testing. Commands can be sent without confirmation, so a successful write is not proof of audible playback.

**Safety:** Start with earbuds out of your ears and a low volume. Do not rely on this prototype for alarms. It does not delete, upload, extract or back up sounds, and does not update firmware. No sounds are distributed in this repository.

## Build

Requirements: macOS, Xcode with iOS support, XcodeGen and a physical iPhone for Bluetooth tests.

```sh
xcodegen generate
open SleepbudsApp.xcodeproj
```

Select your Apple development team and a unique bundle identifier for device signing. The generated Xcode project is not tracked. For an unsigned simulator build:

```sh
xcodebuild -project SleepbudsApp.xcodeproj -scheme SleepbudsApp \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Run hardware-independent protocol tests with `swift test` (Swift 5.9 or newer). These use synthetic data and do not connect to earbuds. The experimental capacity-response decoder is not wired to Bluetooth or the app UI.

## Project planning

The initial roadmap lives in [backlog/INDEX.md](backlog/INDEX.md). Project documentation begins at [docs/INDEX.md](docs/INDEX.md). The bundled [`backlog`](.agents/skills/backlog/SKILL.md) and [`docmap`](.agents/skills/docmap/SKILL.md) agent skills come from [ultr4nerd/skills](https://github.com/ultr4nerd/skills), under their own MIT notice. They require Node 20 or later.

## Acknowledgements and license

Protocol research was informed by [SleepBuds2Revival](https://github.com/chillee151/SleepBuds2Revival), a reverse-engineering project which did not declare a license when reviewed. Its research is not an endorsement of this project; no upstream files are bundled here. The protocol and interoperability are experimental and may vary by firmware. Bose and Sleepbuds are trademarks of their respective owners.

This project's original code is licensed under the [MIT License](LICENSE); third-party components retain their own licenses.
