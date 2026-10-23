-- Light Switch: switches macOS between Light and Dark Mode.
-- Light Switch runs this script from its Application Scripts folder each time you click its menu bar icon.
tell application "System Events"
	tell appearance preferences
		set dark mode to not dark mode
	end tell
end tell
