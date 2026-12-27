# Khutba Connect

Understand every Khutba. Stay connected to your faith.

An early-stage open-source iOS project for Muslims who cannot understand the language of their local Friday sermon. The goal is quiet, readable live translation, with prayer times, Qibla direction and iPhone widgets in future releases.

## Status
This repository contains a SwiftUI starter prototype and Qibla bearing calculation. Live speech recognition, translation, location integration, prayer-time calculations and widgets are planned, not implemented. There are no verified users or download statistics yet.

## Getting started
1. On a Mac, install Xcode 16 or newer.
2. Create an iOS App project named KhutbaConnect, using SwiftUI and Swift, targeting iOS 18 or newer.
3. Replace the generated app and ContentView files with the Swift files in `Sources/KhutbaConnect/` (add all files to the app target).
4. Build and run on an iPhone simulator. A physical iPhone will be needed to test microphone and compass integrations later.

The pure Swift core can also be tested using `swift test` from the repository root on a supported Swift 5.9+ environment.

## Roadmap
See [roadmap](docs/ROADMAP.md), [architecture](docs/ARCHITECTURE.md) and [privacy](docs/PRIVACY.md).

## Contributing
Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Do not upload recordings of sermons or personal information without permission.

## License
MIT, subject to the project owner's approval before public release.
