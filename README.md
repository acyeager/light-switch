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

## How it switches

macOS has no public API for toggling the system appearance, and the Mac App Store sandbox won't let an app send Apple Events to System Events. So Light Switch ships a tiny script, `Resources/ToggleAppearance.applescript`:

```applescript
tell application "System Events" to tell appearance preferences to set dark mode to not dark mode
```

On first launch the app asks the user to save it (one click in a save panel) into its Application Scripts folder, `~/Library/Application Scripts/com.acyeager.lightswitch/`. Scripts there run outside the sandbox through `NSUserAppleScriptTask`, and only the user can put them there. macOS may also ask once for Automation permission to control System Events.
