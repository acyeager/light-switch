# Light Switch

Tiny macOS menu bar app that toggles the system Light/Dark appearance. Left-click toggles; right-click gives icon style, Open at Login, Quit. Distributed free as a GitHub Release (public repo); the Mac App Store refused it twice (2.4.5) and an appeal got no approval. Bundle id `com.acyeager.lightswitch`. See README.md.

- Build: `./Scripts/build.sh` writes `Build/Light Switch.app` (gitignored). `Scripts/package_app_store.sh` packages for App Store upload. The installed copy is /Applications/Light Switch.app, which runs at login.
- Release: `./Scripts/build.sh`, then `ditto -c -k --keepParent "Build/Light Switch.app" Light-Switch.zip` and `gh release create`. The README links to `releases/latest/download/Light-Switch.zip`, so keep that asset name. It's ad-hoc signed (no Developer ID until Adam accepts the latest Program License Agreement), so users click Open Anyway once.
- Toggling runs `Resources/ToggleAppearance.applescript` (compiled to `.scpt` by build.sh) through `NSUserAppleScriptTask`. Outside the sandbox (the download) it runs in-process with NSAppleScript, no setup. Sandboxed (App Store build) the user saves it into `~/Library/Application Scripts/com.acyeager.lightswitch/` via a save panel. **Don't go back to NSAppleScript or an apple-events entitlement:** App Review refused `com.apple.security.temporary-exception.apple-events` (guideline 2.4.5, Oct 2026), and a sandboxed app can't reach System Events any other way.
- **Never commit** `Resources/embedded.provisionprofile` (gitignored), the generated icon set, or `Build/`.
- **The App Store listing links to pages on acyeager.com** (support, privacy, marketing) that live in `~/Projects/portfolio` (repo `acyeager-site`). Don't break those URLs. If the app ever starts collecting data, the privacy policy and the App Store privacy answers must change too. Rules are in the portfolio's CLAUDE.md.
- An older build, `Build/Light Dark Toggle.app`, is still a login item via the `~/Desktop/light dark` symlink.
- GitHub: private `acyeager/light-switch`. Commit and push after changes.
