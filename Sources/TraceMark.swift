import AppKit
import Carbon
import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

// Minimal native prototype. Capture only on the user's explicit menu action
// or hotkey. No streaming, microphone monitoring, or network access.

private struct CaptureTarget {
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let requestedAt: Date
}

private struct CaptureRecord: Codable {
    let id: UUID
    let capturedAt: Date
    let appName: String
    let bundleID: String?
    let windowTitle: String?
    let imageFile: String
    let imageWidth: Int
    let imageHeight: Int
}

private enum CaptureError: LocalizedError {
    case noTarget
    case permission
    case noWindow(String)
    case encodeImage

    var errorDescription: String? {
        switch self {
        case .noTarget:
            return "Open a window in another app and try again."
        case .permission:
            return "TraceMark needs Screen Recording permission to capture your chosen window. Enable it in System Settings > Privacy & Security > Screen & System Audio Recording, then quit and reopen TraceMark."
        case .noWindow(let app):
            return "No visible, capturable window was found for \(app). Open its main window and try again."
        case .encodeImage:
            return "The screenshot could not be written."
        }
    }
}

private enum CaptureStore {
    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TraceMark", isDirectory: true)
            .appendingPathComponent("Captures", isDirectory: true)
    }

    static func ensureDirectory() throws -> URL {
        let url = directory
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        return url
    }

    // Each capture consists of a JPEG and its own JSON record. Staging and
    // renaming keeps incomplete captures out of the visible library.
    static func save(image: CGImage, target: CaptureTarget, title: String?) throws -> URL {
        let root = try ensureDirectory()
        let id = UUID()
        let final = root.appendingPathComponent(id.uuidString, isDirectory: true)
        let staging = root.appendingPathComponent(".\(id.uuidString).partial", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: staging, withIntermediateDirectories: false,
                               attributes: [.posixPermissions: 0o700])
        do {
            let imageURL = staging.appendingPathComponent("screenshot.jpg")
            guard let destination = CGImageDestinationCreateWithURL(imageURL as CFURL,
                    UTType.jpeg.identifier as CFString, 1, nil) else {
                throw CaptureError.encodeImage
            }
            let properties = [kCGImageDestinationLossyCompressionQuality as String: 0.82] as CFDictionary
            CGImageDestinationAddImage(destination, image, properties)
            guard CGImageDestinationFinalize(destination) else { throw CaptureError.encodeImage }

            let record = CaptureRecord(id: id, capturedAt: target.requestedAt,
                appName: target.appName, bundleID: target.bundleID, windowTitle: title,
                imageFile: "screenshot.jpg", imageWidth: image.width, imageHeight: image.height)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let metaURL = staging.appendingPathComponent("metadata.json")
            try encoder.encode(record).write(to: metaURL, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: imageURL.path)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: metaURL.path)
            try fm.moveItem(at: staging, to: final)
            return final
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }
}

private enum WindowCapture {
    static func capture(target: CaptureTarget) async throws -> (CGImage, String?) {
        // Snapshot the window stacking order before awaiting ScreenCaptureKit.
        // The first matching standard window is the best available candidate.
        let rows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                             kCGNullWindowID) as? [[String: Any]] ?? []
        let orderedIDs: [CGWindowID] = rows.compactMap { row in
            guard let owner = row[kCGWindowOwnerPID as String] as? NSNumber,
                  owner.int32Value == target.pid,
                  let layer = row[kCGWindowLayer as String] as? NSNumber,
                  layer.intValue == 0,
                  let number = row[kCGWindowNumber as String] as? NSNumber else { return nil }
            return number.uint32Value
        }

        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        let candidates = content.windows.filter { window in
            window.owningApplication?.processID == target.pid &&
            window.isOnScreen && window.windowLayer == 0 &&
            window.frame.width >= 80 && window.frame.height >= 80
        }
        let byID = Dictionary(uniqueKeysWithValues: candidates.map { ($0.windowID, $0) })
        let selected = orderedIDs.lazy.compactMap { byID[$0] }.first ?? candidates.first
        guard let window = selected else { throw CaptureError.noWindow(target.appName) }

        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        // Keep a useful screenshot while limiting memory and disk consumption.
        let width = max(window.frame.width, 1)
        let height = max(window.frame.height, 1)
        let scale = min(1.5, 1800 / max(width, height))
        config.width = max(1, Int((width * scale).rounded()))
        config.height = max(1, Int((height * scale).rounded()))
        config.showsCursor = false
        config.capturesAudio = false
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter,
                                                               configuration: config)
        return (image, window.title)
    }
}

@MainActor
private final class TraceMarkDelegate: NSObject, NSApplicationDelegate {
    private var status: NSStatusItem?
    private var infoItem: NSMenuItem?
    private var lastExternalApp: NSRunningApplication?
    private var lastCapture: URL?
    private var gallery: GalleryWindowController?
    private var isCapturing = false
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let current = NSWorkspace.shared.frontmostApplication
        if current?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            lastExternalApp = current
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        configureMenu()
        registerShortcut()
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let key = hotKey { UnregisterEventHotKey(key) }
        if let handler = handler { RemoveEventHandler(handler) }
    }

    @objc private func appActivated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        lastExternalApp = app
    }

    private func configureMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status = item
        item.button?.imagePosition = .imageOnly
        setIcon("bookmark", fallback: "TM")
        item.button?.toolTip = "TraceMark"
        let menu = NSMenu()
        menu.autoenablesItems = false
        let heading = NSMenuItem(title: "TraceMark v0.2", action: nil, keyEquivalent: "")
        heading.isEnabled = false
        menu.addItem(heading)
        let capture = NSMenuItem(title: "Capture Active Window", action: #selector(captureAction), keyEquivalent: "")
        capture.target = self
        menu.addItem(capture)
        infoItem = NSMenuItem(title: "Shortcut: ⌥⇧M", action: nil, keyEquivalent: "")
        infoItem?.isEnabled = false
        if let infoItem { menu.addItem(infoItem) }
        menu.addItem(.separator())
        let openGallery = NSMenuItem(title: "Open Library", action: #selector(openGalleryAction), keyEquivalent: "g")
        openGallery.target = self
        menu.addItem(openGallery)
        let openLast = NSMenuItem(title: "Open Last Capture", action: #selector(openLastCapture), keyEquivalent: "")
        openLast.target = self
        menu.addItem(openLast)
        let openFolder = NSMenuItem(title: "Open Captures Folder", action: #selector(openFolderAction), keyEquivalent: "")
        openFolder.target = self
        menu.addItem(openFolder)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit TraceMark", action: #selector(quitAction), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        status?.menu = menu
    }

    private func setIcon(_ name: String, fallback: String) {
        if let image = NSImage(systemSymbolName: name, accessibilityDescription: "TraceMark") {
            image.isTemplate = true
            status?.button?.image = image
            status?.button?.title = ""
        } else {
            status?.button?.image = nil
            status?.button?.title = fallback
        }
    }

    private func registerShortcut() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let delegate = Unmanaged<TraceMarkDelegate>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in delegate.requestCapture() }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard result == noErr else {
            infoItem?.title = "Shortcut unavailable (use menu)"
            return
        }
        let identifier = EventHotKeyID(signature: OSType(0x544D4B31), id: 1) // TMK1
        let registration = RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(optionKey | shiftKey),
            identifier, GetApplicationEventTarget(), 0, &hotKey)
        if registration != noErr { infoItem?.title = "Shortcut unavailable (use menu)" }
    }

    @objc private func captureAction() { requestCapture() }

    private func requestCapture() {
        guard !isCapturing else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let app = (front?.processIdentifier == ownPID || front == nil) ? lastExternalApp : front
        guard let app, !app.isTerminated, app.processIdentifier != ownPID else {
            showError(CaptureError.noTarget)
            return
        }
        let target = CaptureTarget(pid: app.processIdentifier,
            appName: app.localizedName ?? app.bundleIdentifier ?? "Unknown app",
            bundleID: app.bundleIdentifier, requestedAt: Date())

        // Never prompt for access until a capture was explicitly requested.
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            showError(CaptureError.permission)
            return
        }
        isCapturing = true
        setIcon("circle.dotted", fallback: "…")
        status?.button?.toolTip = "Capturing \(target.appName)"
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isCapturing = false }
            do {
                let (image, title) = try await WindowCapture.capture(target: target)
                let path = try CaptureStore.save(image: image, target: target, title: title)
                self.lastCapture = path
                self.gallery?.refresh()
                self.status?.button?.toolTip = "Saved capture from \(target.appName)"
                self.setIcon("checkmark.circle", fallback: "✓")
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                self.setIcon("bookmark", fallback: "TM")
            } catch {
                self.setIcon("bookmark", fallback: "TM")
                self.status?.button?.toolTip = "Capture failed"
                self.showError(error)
            }
        }
    }

    private func showError(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "TraceMark could not capture"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc private func openGalleryAction() {
        if gallery == nil {
            let controller = GalleryWindowController()
            controller.onClose = { [weak self] in self?.gallery = nil }
            gallery = controller
        }
        gallery?.show()
    }

    @objc private func openLastCapture() {
        if let lastCapture { NSWorkspace.shared.open(lastCapture) }
        else { openFolderAction() }
    }

    @objc private func openFolderAction() {
        do { NSWorkspace.shared.open(try CaptureStore.ensureDirectory()) }
        catch { showError(error) }
    }

    @objc private func quitAction() { NSApp.terminate(nil) }
}

@main
@MainActor
private enum TraceMarkMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = TraceMarkDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
