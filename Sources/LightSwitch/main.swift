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

private final class AppearanceController {
    enum ToggleError: Error {
        case scriptFailed(code: Int, message: String)

        var isPermissionDenied: Bool {
            if case .scriptFailed(let code, _) = self { return code == -1743 }
            return false
        }
    }

    // Compiled once and reused; compiling on every toggle is wasted work.
    private lazy var toggleScript: NSAppleScript? = {
        let script = NSAppleScript(source: """
        tell application "System Events"
            tell appearance preferences
                set dark mode to not dark mode
            end tell
        end tell
        """)
        script?.compileAndReturnError(nil)
        return script
    }()

    /// Reads the current system appearance locally, without an Apple Event round trip.
    var isDarkMode: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    func toggle() throws {
        var error: NSDictionary?
        toggleScript?.executeAndReturnError(&error)
        if let error {
            throw ToggleError.scriptFailed(
                code: error[NSAppleScript.errorNumber] as? Int ?? 0,
                message: error[NSAppleScript.errorMessage] as? String ?? "Unknown error"
            )
        }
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
        do {
            try appearanceController.toggle()
        } catch let error as AppearanceController.ToggleError {
            presentError(error)
        } catch {}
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
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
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
