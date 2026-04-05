# Artemis II Lunar Countdown

<img width="922" height="439" alt="Screenshot 2026-04-06 at 00 08 16" src="https://github.com/user-attachments/assets/f3c42230-cb94-45fd-b413-33a970c9eb55" />

Artemis II Lunar Countdown is a macOS menu bar app for following NASA's Artemis II mission with live countdowns, mission phases, mission elapsed time, crew info, telemetry context, and a space-themed Earth-Moon-Orion mission view.

## Download

[Download the latest macOS release](https://github.com/aaronoleary/artemis-ii-lunar-countdown/releases/latest)

If macOS blocks the app the first time you open it:

1. Open Finder
2. Right-click the app
3. Choose `Open`
4. Click `Open` again in the warning dialog

After that first launch, macOS should let you open it normally.

## Features

- Live countdowns to major Artemis II mission events
- Mission phases including outbound, lunar flyby, return leg, re-entry, and splashdown
- Mission elapsed time (MET)
- Artemis II crew roster
- NASA-sourced mission schedule and public update data
- Menu bar-only macOS app built with SwiftUI

## Build From Source

1. Open `ArtemisIILunarCountdown.xcodeproj` in Xcode
2. Select the `Artemis II Lunar Countdown` scheme
3. Choose `My Mac` as the destination
4. Run the app

Requirements:

- macOS 13 or later
- Xcode 15 or later recommended

## Project Layout

- `ArtemisIILunarCountdown/` - Swift source, assets, and app plist
- `ArtemisIILunarCountdown.xcodeproj/` - Xcode project

## Data Sources

The app uses publicly available NASA mission pages and updates, including:

- `https://www.nasa.gov/missions/artemis/artemis-2/nasa-sets-coverage-for-artemis-ii-moon-mission/`
- `https://www.nasa.gov/blogs/missions/2026/04/04/artemis-ii-flight-day-4-deep-space-flying-lunar-flyby-prep/`
- `https://www.nasa.gov/blogs/missions/2026/04/01/live-artemis-ii-launch-day-updates/`
- `https://www.nasa.gov/mission/artemis-ii/`
- `https://www.nasa.gov/trackartemis`

