# Artemis II Lunar Countdown

Artemis II Lunar Countdown is a macOS menu bar app built with SwiftUI. It shows a live Artemis II mission timeline with flyby countdowns, mission phases, crew, telemetry context, and a compact Earth-Moon-Orion mission track.

## Requirements

- macOS 13 or later
- Xcode 15 or later recommended

## Open and Run

1. Open `/Users/aaronoleary/Documents/Playground/ArtemisIILunarCountdown.xcodeproj` in Xcode.
2. Select the `Artemis II Lunar Countdown` scheme.
3. Set the destination to `My Mac`.
4. Press Run.

Notes:

- `LSUIElement = YES` is already set in `ArtemisIILunarCountdown-Info.plist`, so the app stays out of the Dock and Cmd+Tab.
- The app is menu-bar-only and includes its own `Quit` button in the popover.

## Archive a Release Build

In Xcode:

1. Choose `Product` -> `Archive`.
2. When Organizer opens, choose `Distribute App`.
3. Pick `Copy App` to export the `.app`.
4. Zip the exported `.app` before uploading it to GitHub Releases.

CLI archive command:

```bash
xcodebuild -project /Users/aaronoleary/Documents/Playground/ArtemisIILunarCountdown.xcodeproj \
  -scheme "Artemis II Lunar Countdown" \
  -configuration Release \
  -destination "platform=macOS" \
  archive \
  -archivePath /Users/aaronoleary/Documents/Playground/ArtemisIILunarCountdown.xcarchive
```

The archived app will be inside:

`/Users/aaronoleary/Documents/Playground/ArtemisIILunarCountdown.xcarchive/Products/Applications/`

## Publish to GitHub

Initialize and commit:

```bash
cd /Users/aaronoleary/Documents/Playground
git init
git add .gitignore ArtemisIILunarCountdown ArtemisIILunarCountdown.xcodeproj
git commit -m "Initial Artemis II Lunar Countdown app"
```

Then create an empty GitHub repo and push:

```bash
git remote add origin https://github.com/YOUR_USERNAME/artemis-ii-lunar-countdown.git
git branch -M main
git push -u origin main
```

## NASA Sources

- `https://www.nasa.gov/missions/artemis/artemis-2/nasa-sets-coverage-for-artemis-ii-moon-mission/`
- `https://www.nasa.gov/blogs/missions/2026/04/04/artemis-ii-flight-day-4-deep-space-flying-lunar-flyby-prep/`
- `https://www.nasa.gov/blogs/missions/2026/04/01/live-artemis-ii-launch-day-updates/`
- `https://www.nasa.gov/mission/artemis-ii/`
- `https://www.nasa.gov/trackartemis`
- `https://www.nasa.gov/missions/artemis-ii/arow/`
