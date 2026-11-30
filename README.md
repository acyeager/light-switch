# Light Switch

A tiny macOS menu bar app that toggles the system Light/Dark appearance.

## Download

**[Download Light Switch for Mac](https://github.com/acyeager/light-switch/releases/latest/download/Light-Switch.zip)** (free, macOS 14 or later, Apple silicon and Intel).

1. Unzip it and drag **Light Switch** into **Applications**.
2. Open it. macOS will say it can't verify the developer, because the app isn't notarized. Click **Done**, then open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Light Switch. You only do this once.
3. Click the half-circle icon in the menu bar. The first time, macOS asks to let Light Switch control System Events; click **Allow**.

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

macOS has no public API for toggling the system appearance, so Light Switch runs a tiny bundled script, `Resources/ToggleAppearance.applescript`:

```applescript
tell application "System Events" to tell appearance preferences to set dark mode to not dark mode
```

The download runs it directly with `NSAppleScript`. macOS asks once for permission to control System Events.

The Mac App Store build is sandboxed and can't send Apple Events, so it asks the user to save the script into `~/Library/Application Scripts/com.acyeager.lightswitch/` and runs it with `NSUserAppleScriptTask`. Apple rejected both that and the apple-events entitlement (guideline 2.4.5), so that build was never approved.
