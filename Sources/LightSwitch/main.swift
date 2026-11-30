import AppKit
import ServiceManagement

private enum IconStyle: String, CaseIterable {
    case halfCircle
    case sunMoon

    private static let defaultsKey = "iconStyle"

    var title: String {
        switch self {
        case .halfCircle: return "Half Circle"
        case .sunMoon: return "Sun and Moon"
        }
    }

    static var current: IconStyle {
        get { UserDefaults.standard.string(forKey: defaultsKey).flatMap(IconStyle.init) ?? .halfCircle }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    func image(isDarkMode dark: Bool) -> NSImage? {
        let description = dark ? "Dark Mode" : "Light Mode"
        let image: NSImage?
        switch self {
        case .halfCircle:
            image = Self.halfCircle(isDarkMode: dark)
            image?.accessibilityDescription = description
        case .sunMoon:
            image = NSImage(systemSymbolName: dark ? "moon.fill" : "sun.max.fill", accessibilityDescription: description)
        }
        image?.isTemplate = true
        return image
    }

    private static func halfCircle(isDarkMode: Bool) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let rect = NSRect(x: 1.5, y: 1.5, width: 15, height: 15)
            let center = NSPoint(x: rect.midX, y: rect.midY)
            NSColor.black.set()

            let circle = NSBezierPath(ovalIn: rect)
            circle.lineWidth = 1.8
            circle.stroke()

            let half = NSBezierPath()
            half.move(to: NSPoint(x: rect.midX, y: rect.minY))
            half.appendArc(withCenter: center, radius: rect.width / 2, startAngle: 270, endAngle: 90, clockwise: !isDarkMode)
            half.close()
            half.fill()
            return true
        }
    }
}

/// Switches appearance with the bundled ToggleAppearance script.
/// Direct download (no sandbox): runs it in-process with NSAppleScript, no setup needed.
/// Sandboxed (App Store build): the sandbox can't send Apple Events to System Events, so it runs a copy the
/// user saved into the app's Application Scripts folder through NSUserAppleScriptTask.
private final class AppearanceController {
    enum ToggleError: Error {
        case notInstalled
        case scriptFailed(code: Int, message: String)

        var isPermissionDenied: Bool {
            if case .scriptFailed(let code, _) = self { return code == -1743 }
            return false
        }
    }

    static let scriptName = "ToggleAppearance.scpt"
    static let isSandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil

    // Loaded and compiled once; only used outside the sandbox.
    private lazy var bundledScript: NSAppleScript? = {
        guard let url = Bundle.main.url(forResource: "ToggleAppearance", withExtension: "scpt") else { return nil }
        return NSAppleScript(contentsOf: url, error: nil)
    }()

    var scriptsDirectory: URL? {
        try? FileManager.default.url(for: .applicationScriptsDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
    }

    var installedScriptURL: URL? {
        scriptsDirectory?.appendingPathComponent(Self.scriptName)
    }

    var isScriptInstalled: Bool {
        guard Self.isSandboxed else { return true }
        return installedScriptURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    /// Reads the current system appearance locally, without an Apple Event round trip.
    var isDarkMode: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    func toggle(completion: @escaping (ToggleError?) -> Void) {
        if !Self.isSandboxed {
            var error: NSDictionary?
            bundledScript?.executeAndReturnError(&error)
            completion(error.map {
                .scriptFailed(code: $0[NSAppleScript.errorNumber] as? Int ?? 0,
                              message: $0[NSAppleScript.errorMessage] as? String ?? "Unknown error")
            })
            return
        }
        guard isScriptInstalled, let url = installedScriptURL, let task = try? NSUserAppleScriptTask(url: url) else {
            completion(.notInstalled)
            return
        }
        task.execute(withAppleEvent: nil) { _, error in
            let failure = error.map { error -> ToggleError in
                let info = (error as NSError).userInfo
                return .scriptFailed(
                    code: info[NSAppleScript.errorNumber] as? Int ?? (error as NSError).code,
                    message: info[NSAppleScript.errorMessage] as? String ?? error.localizedDescription
                )
            }
            DispatchQueue.main.async { completion(failure) }
        }
    }

    /// Asks the user to save the bundled script into the scripts folder (the only way it can get there).
    func installScript(completion: @escaping (Bool) -> Void) {
        guard let directory = scriptsDirectory,
              let bundled = Bundle.main.url(forResource: "ToggleAppearance", withExtension: "scpt") else {
            completion(false)
            return
        }
        let panel = NSSavePanel()
        panel.directoryURL = directory
        panel.nameFieldStringValue = Self.scriptName
        panel.canCreateDirectories = false
        panel.showsTagField = false
        panel.title = "Install Light Switch Script"
        panel.message = "Click Install to save the script into Light Switch's scripts folder. Don't change the folder."
        panel.prompt = "Install"

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let chosen = panel.url else {
            completion(false)
            return
        }
        guard chosen.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL else {
            Self.showAlert(message: "Save it in the folder that was already selected",
                           detail: "Light Switch can only run the script from its own scripts folder. Choose Set Up Light Switch… from the menu to try again.")
            completion(false)
            return
        }
        do {
            let destination = directory.appendingPathComponent(Self.scriptName)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: bundled, to: destination)
            completion(true)
        } catch {
            Self.showAlert(message: "Couldn't install the script", detail: error.localizedDescription)
            completion(false)
        }
    }

    static func showAlert(message: String, detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let appearanceController = AppearanceController()
    private var statusItem: NSStatusItem!
    private var appearanceObservation: NSKeyValueObservation?
    private let menu = NSMenu()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.setAccessibilityLabel("Light Switch")
        }
        menu.delegate = self
        updateIcon()

        // Keeps the icon correct when appearance changes elsewhere (System Settings, Control Center, Auto).
        appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateIcon() }
        }

        if !appearanceController.isScriptInstalled {
            DispatchQueue.main.async { self.runSetup(thenToggle: false) }
        }
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            toggleAppearance()
        }
    }

    func toggleAppearance() {
        appearanceController.toggle { [weak self] error in
            guard let self, let error else { return }
            if case .notInstalled = error {
                self.runSetup(thenToggle: true)
            } else {
                self.presentError(error)
            }
        }
    }

    /// One-time setup: explains why, then has the user save the script into the app's scripts folder.
    private func runSetup(thenToggle: Bool) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "One-time setup"
        alert.informativeText = "To switch Light and Dark Mode, Light Switch uses a small script that you save into its scripts folder. Click Continue, then click Install in the next window. You only need to do this once."
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "Not Now")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        appearanceController.installScript { [weak self] installed in
            if installed && thenToggle { self?.toggleAppearance() }
        }
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let dark = appearanceController.isDarkMode
        button.image = IconStyle.current.image(isDarkMode: dark)
        button.toolTip = "Click to switch to \(dark ? "Light" : "Dark") Mode. Right-click for options."
    }

    // MARK: Menu

    private func showMenu() {
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
    }

    func menuDidClose(_ menu: NSMenu) {
        // Detach so a left-click toggles instead of opening the menu.
        statusItem.menu = nil
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if !appearanceController.isScriptInstalled {
            menu.addItem(NSMenuItem(title: "Set Up Light Switch…", action: #selector(setUpFromMenu), keyEquivalent: ""))
            menu.addItem(.separator())
        }

        menu.addItem(NSMenuItem(
            title: appearanceController.isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode",
            action: #selector(toggleFromMenu),
            keyEquivalent: ""
        ))
        menu.addItem(.separator())

        menu.addItem(makeIconPicker())
        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLoginItem), keyEquivalent: "")
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Light Switch", action: #selector(quit), keyEquivalent: "q"))

        for item in menu.items where item.action != nil {
            item.target = self
        }
    }

    /// A native palette row of the icon styles, shown inline under a "Menu Bar Icon" header.
    private func makeIconPicker() -> NSMenuItem {
        let dark = appearanceController.isDarkMode
        let styles = IconStyle.allCases
        let palette = NSMenu()
        palette.presentationStyle = .palette
        palette.selectionMode = .selectOne
        for style in styles {
            let option = NSMenuItem(title: style.title, action: #selector(selectIconStyle(_:)), keyEquivalent: "")
            option.image = style.image(isDarkMode: dark)
            option.representedObject = style.rawValue
            option.state = style == .current ? .on : .off
            option.target = self
            palette.addItem(option)
        }

        let item = NSMenuItem(title: "Menu Bar Icon", action: nil, keyEquivalent: "")
        item.submenu = palette
        return item
    }

    @objc private func toggleFromMenu() {
        toggleAppearance()
    }

    @objc private func setUpFromMenu() {
        runSetup(thenToggle: false)
    }

    @objc private func selectIconStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = IconStyle(rawValue: raw) else { return }
        IconStyle.current = style
        updateIcon()
    }

    @objc private func toggleLoginItem() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            showAlert(message: "Couldn't change Open at Login", detail: error.localizedDescription)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: Alerts

    private func presentError(_ error: AppearanceController.ToggleError) {
        guard error.isPermissionDenied else {
            if case .scriptFailed(_, let message) = error {
                showAlert(message: "Couldn't switch appearance", detail: message)
            }
            return
        }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Light Switch needs permission"
        alert.informativeText = "To change the system appearance, allow Light Switch to control System Events in Privacy & Security > Automation."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    private func showAlert(message: String, detail: String) {
        AppearanceController.showAlert(message: message, detail: detail)
    }
}

@main
private enum LightSwitchMain {
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}
