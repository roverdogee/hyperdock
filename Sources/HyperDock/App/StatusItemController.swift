import AppKit

/// Owns HyperDock's optional menu-bar presence.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        // Older builds let AppKit remember visibility but then forced the icon visible at
        // every launch. Import that old state once, then use HyperDock's explicit setting.
        let appKitRestoredVisibility = statusItem.isVisible
        Preferences.shared.migrateMenuBarVisibilityIfNeeded(
            appKitIsVisible: appKitRestoredVisibility)
        statusItem.isVisible = !Preferences.shared.hideMenuBarIcon

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "macwindow.on.rectangle",
                                   accessibilityDescription: "HyperDock")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Rebuilt on every open so the titles follow a live language change — AppKit menus
    /// do not participate in the SwiftUI environment and would otherwise keep the
    /// language they were first built with.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let previews = item("Window Previews",
                            symbol: Preferences.shared.windowPreviewsEnabled
                                ? "macwindow.on.rectangle" : "macwindow.badge.plus",
                            action: #selector(togglePreviews))
        // A checkmark and an icon cannot share the same slot, so the state is carried by
        // the label instead. Left as a plain item, AppKit reserves the mark column and
        // every icon in the menu shifts right to make room for it.
        previews.title = Localization.string(
            Preferences.shared.windowPreviewsEnabled ? "Window Previews On" : "Window Previews Off")
        menu.addItem(previews)

        if !Permissions.shared.requiredGranted {
            menu.addItem(.separator())
            let warning = item("Permissions needed",
                               symbol: "exclamationmark.triangle.fill",
                               action: #selector(openSettings))
            warning.image?.isTemplate = false
            menu.addItem(warning)
        }

        menu.addItem(.separator())

        menu.addItem(item("Hide Menu Bar Icon",
                          symbol: "eye.slash",
                          action: #selector(hideMenuBarIcon)))

        menu.addItem(.separator())

        menu.addItem(item("Settings…",
                          symbol: "gearshape",
                          action: #selector(openSettings),
                          key: ","))
        menu.addItem(item("Quit HyperDock",
                          symbol: "power",
                          action: #selector(quit),
                          key: "q"))
    }

    /// Builds a menu item with a consistently sized template icon.
    ///
    /// Every item gets one. Previously only "Settings…" appeared to have an icon — that
    /// was macOS supplying its own for a standard `⌘,` settings item — so the menu read
    /// as one icon and three stragglers, with the labels failing to line up.
    ///
    /// The symbols are pinned to a `.small` scale configuration so glyphs of differing
    /// natural widths (a gear against a power symbol) occupy the same box and the titles
    /// start on a single vertical line.
    private func item(_ key: String.LocalizationValue,
                      symbol: String,
                      action: Selector,
                      key equivalent: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: Localization.string(key),
                                  action: action,
                                  keyEquivalent: equivalent)
        menuItem.target = self

        let configuration = NSImage.SymbolConfiguration(scale: .small)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        menuItem.image = image
        return menuItem
    }

    @objc private func togglePreviews() {
        Preferences.shared.windowPreviewsEnabled.toggle()
    }

    /// Removes the icon from the menu bar until the user explicitly restores it.
    ///
    /// HyperDock keeps running — previews are unaffected. The icon
    /// returns when the already-running app is opened again from Applications (or via
    /// its settings hot key), which also clears the persisted hidden state.
    @objc private func hideMenuBarIcon() {
        if !Preferences.shared.hasSeenHideIconNotice {
            let alert = NSAlert()
            alert.messageText = Localization.string("Hide the menu bar icon?")
            alert.informativeText = Localization.string(
                "HyperDock keeps running and window previews still work. To bring the icon back, open HyperDock again from your Applications folder.")
            alert.addButton(withTitle: Localization.string("Hide Icon"))
            alert.addButton(withTitle: Localization.string("Cancel"))
            alert.alertStyle = .informational

            // The alert needs the app forward to be seen at all, since an agent app is
            // never frontmost on its own.
            NSApp.activate(ignoringOtherApps: true)
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            Preferences.shared.hasSeenHideIconNotice = true
        }

        Preferences.shared.hideMenuBarIcon = true
        statusItem.isVisible = false
    }

    /// Restores the icon. Called when the app is re-opened.
    func showMenuBarIcon() {
        Preferences.shared.hideMenuBarIcon = false
        statusItem.isVisible = true
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.show(selecting: .general)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
