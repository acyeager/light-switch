# Light Switch

Tiny macOS menu bar app that toggles the system Light/Dark appearance. Left-click toggles; right-click gives icon style, Open at Login, Quit. It's on the Mac App Store (bundle id `com.acyeager.lightswitch`). See README.md.

- Build: `./Scripts/build.sh` writes `Build/Light Switch.app` (gitignored). `Scripts/package_app_store.sh` packages for App Store upload. The installed copy is /Applications/Light Switch.app, which runs at login.
- Toggling runs `Resources/ToggleAppearance.applescript` (compiled to `.scpt` by build.sh) through `NSUserAppleScriptTask`. On first launch the user saves it into `~/Library/Application Scripts/com.acyeager.lightswitch/` via a save panel. **Don't go back to NSAppleScript or an apple-events entitlement:** App Review refused `com.apple.security.temporary-exception.apple-events` (guideline 2.4.5, Oct 2026), and a sandboxed app can't reach System Events any other way.
- **Never commit** `Resources/embedded.provisionprofile` (gitignored), the generated icon set, or `Build/`.
- **The App Store listing links to pages on acyeager.com** (support, privacy, marketing) that live in `~/Projects/portfolio` (repo `acyeager-site`). Don't break those URLs. If the app ever starts collecting data, the privacy policy and the App Store privacy answers must change too. Rules are in the portfolio's CLAUDE.md.
- An older build, `Build/Light Dark Toggle.app`, is still a login item via the `~/Desktop/light dark` symlink.
- GitHub: private `acyeager/light-switch`. Commit and push after changes.
