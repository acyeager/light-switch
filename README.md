# Light Switch

A tiny macOS menu bar app that toggles the system Light/Dark appearance.

## Behavior

- Left-click the menu bar icon to toggle global appearance.
- Right-click the menu bar icon for icon style, Open at Login, and Quit.

## Native macOS equivalent

macOS includes built-in Light/Dark/Auto appearance controls in System Settings and Control Center, but it does not provide a built-in one-click menu bar toggle. This app fills that gap.

## Build

```sh
./Scripts/build.sh
```

The app bundle is written to:

```text
Build/Light Switch.app
```

The default bundle identifier is `com.acyeager.lightswitch`. Use the same identifier when creating the App Store Connect app record.

## Permission note

macOS does not expose a public Swift API for globally toggling system appearance. This app uses the supported AppleScript/System Events route:

```applescript
tell application "System Events" to tell appearance preferences to set dark mode to not dark mode
```

On first use, macOS may ask for Automation permission so the app can control System Events.
