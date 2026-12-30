import AppKit
import SwiftUI
import Combine
import Foundation
import ImageIO
import CoreGraphics

// v0.2 deliberately reuses v0.1's local metadata + JPEG storage.
// Editing merges new fields into JSON, keeping existing capture fields intact.
private struct LibraryRecord: Codable {
    let id: UUID
    let capturedAt: Date
    let appName: String
    let bundleID: String?
    let windowTitle: String?
    let imageFile: String
    let imageWidth: Int
    let imageHeight: Int
    var customTitle: String?
    var note: String?
    var collection: String?
    var tags: [String]?
    var starred: Bool?
    var archived: Bool?
}

private struct LibraryEntry: Identifiable {
    let record: LibraryRecord
    let directory: URL
    var id: UUID { record.id }
    var title: String {
        if let title = record.customTitle, !title.isEmpty { return title }
        if let title = record.windowTitle, !title.isEmpty { return title }
        return record.appName
    }
    var imageURL: URL { directory.appendingPathComponent("screenshot.jpg") }
    var metadataURL: URL { directory.appendingPathComponent("metadata.json") }
    var collectionName: String { record.collection ?? "" }
    var tagNames: [String] { record.tags ?? [] }
    var isStarred: Bool { record.starred ?? false }
    var isArchived: Bool { record.archived ?? false }
    var searchable: String {
        [title, record.appName, record.windowTitle ?? "", record.note ?? "", collectionName, tagNames.joined(separator: " ")]
            .joined(separator: " ")
    }
}

private struct LibraryScan {
    let entries: [LibraryEntry]
    let skipped: Int
}

private enum LibraryFiles {
    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TraceMark", isDirectory: true)
            .appendingPathComponent("Captures", isDirectory: true)
    }

    static func scan() throws -> LibraryScan {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return LibraryScan(entries: [], skipped: 0) }
        let folders = try fm.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [.skipsHiddenFiles])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var entries: [LibraryEntry] = []
        var skipped = 0
        for folder in folders {
            guard let folderID = UUID(uuidString: folder.lastPathComponent) else { continue }
            do {
                let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard values.isDirectory == true, values.isSymbolicLink != true else { skipped += 1; continue }
                let metadata = folder.appendingPathComponent("metadata.json")
                let image = folder.appendingPathComponent("screenshot.jpg")
                let files: [URL] = [metadata, image]
                guard files.allSatisfy({ url in
                    guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else { return false }
                    return values.isRegularFile == true && values.isSymbolicLink != true
                }) else { skipped += 1; continue }
                let record = try decoder.decode(LibraryRecord.self, from: Data(contentsOf: metadata))
                guard folderID == record.id, record.imageFile == "screenshot.jpg" else { skipped += 1; continue }
                entries.append(LibraryEntry(record: record, directory: folder))
            } catch { skipped += 1 }
        }
        return LibraryScan(entries: entries.sorted { $0.record.capturedAt > $1.record.capturedAt }, skipped: skipped)
    }

    static func edit(_ entry: LibraryEntry, title: String, note: String, collection: String,
                     tags: [String], starred: Bool, archived: Bool) throws {
        let existing = try Data(contentsOf: entry.metadataURL)
        guard var json = try JSONSerialization.jsonObject(with: existing) as? [String: Any],
              let idString = json["id"] as? String, UUID(uuidString: idString) == entry.id else {
            throw CocoaError(.fileReadCorruptFile)
        }
        json["customTitle"] = title.trimmingCharacters(in: .whitespacesAndNewlines)
        json["note"] = note
        json["collection"] = collection.trimmingCharacters(in: .whitespacesAndNewlines)
        json["tags"] = tags
        json["starred"] = starred
        json["archived"] = archived
        let data = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: entry.metadataURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: entry.metadataURL.path)
    }
}

@MainActor
private final class GalleryStore: ObservableObject {
    @Published var entries: [LibraryEntry] = []
    @Published var isLoading = false
    @Published var skipped = 0
    @Published var error: String?
    private var refreshID = UUID()

    func refresh() {
        let token = UUID()
        refreshID = token
        isLoading = true
        error = nil
        Task { @MainActor [weak self] in
            do {
                let scan = try await Task.detached(priority: .utility) { try LibraryFiles.scan() }.value
                guard let self, self.refreshID == token else { return }
                self.entries = scan.entries
                self.skipped = scan.skipped
                self.isLoading = false
            } catch {
                guard let self, self.refreshID == token else { return }
                self.error = error.localizedDescription
                self.isLoading = false
            }
        }
    }
}

private enum GalleryScope: Hashable {
    case all, favourites, archived, app(String), collection(String)
    var title: String {
        switch self {
        case .all: return "All captures"
        case .favourites: return "Favourites"
        case .archived: return "Archived"
        case .app(let name), .collection(let name): return name
        }
    }
    var icon: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .favourites: return "star"
        case .archived: return "archivebox"
        case .app: return "app"
        case .collection: return "folder"
        }
    }
    func includes(_ entry: LibraryEntry) -> Bool {
        switch self {
        case .all: return !entry.isArchived
        case .favourites: return entry.isStarred && !entry.isArchived
        case .archived: return entry.isArchived
        case .app(let name): return entry.record.appName == name && !entry.isArchived
        case .collection(let name): return entry.collectionName == name && !entry.isArchived
        }
    }
}

private enum GalleryLayout: String, CaseIterable {
    case grid, list
}

// ObservableObject is used instead of SwiftUI @State, whose new macro
// implementation is unavailable in the user's standalone Command Line Tools.
@MainActor
private final class ThumbnailModel: ObservableObject {
    @Published private(set) var image: NSImage?
    private var generation = UUID()

    func load(url: URL, maxPixels: Int) async {
        let token = UUID()
        generation = token
        image = nil
        let cgImage = await Task.detached(priority: .utility) { () -> CGImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL,
                [kCGImageSourceShouldCache as String: false] as CFDictionary) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixels,
                kCGImageSourceShouldCacheImmediately: true
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }.value
        guard generation == token, !Task.isCancelled, let cgImage else { return }
        image = NSImage(cgImage: cgImage, size: .zero)
    }

    func clear() {
        generation = UUID()
        image = nil
    }
}

@MainActor
private final class DetailDraft: ObservableObject, Identifiable {
    let entry: LibraryEntry
    let thumbnail = ThumbnailModel()
    let id: UUID
    @Published var title: String
    @Published var note: String
    @Published var collection: String
    @Published var tags: String
    @Published var starred: Bool
    @Published var archived: Bool
    @Published var error: String?

    init(entry: LibraryEntry) {
        self.entry = entry
        id = entry.id
        title = entry.record.customTitle ?? entry.title
        note = entry.record.note ?? ""
        collection = entry.collectionName
        tags = entry.tagNames.joined(separator: ", ")
        starred = entry.isStarred
        archived = entry.isArchived
    }
}

@MainActor
private final class GalleryUIState: ObservableObject {
    @Published var scope: GalleryScope = .all
    @Published var query = ""
    @Published var layout: GalleryLayout = .grid
    @Published var selected: DetailDraft?
    private var models: [String: ThumbnailModel] = [:]

    func thumbnail(for entry: LibraryEntry, layout: GalleryLayout) -> ThumbnailModel {
        let key = entry.id.uuidString + layout.rawValue
        if let model = models[key] { return model }
        let model = ThumbnailModel()
        models[key] = model
        return model
    }

    func select(_ entry: LibraryEntry) { selected = DetailDraft(entry: entry) }
}

// Decode resized thumbnails directly using ImageIO instead of loading full-size
// images. Visible cards retain their models; disappearing cards release images.
@MainActor
private struct CaptureThumbnail: View {
    let url: URL
    let maxPixels: Int
    @ObservedObject var model: ThumbnailModel
    var fill = true

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.gray.opacity(0.12)
                if let image = model.image {
                    if fill {
                        Image(nsImage: image).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    } else {
                        Image(nsImage: image).resizable().scaledToFit()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                    }
                } else {
                    Image(systemName: "photo").font(.system(size: 24)).foregroundStyle(.secondary)
                }
            }
        }
        .task(id: url) { await model.load(url: url, maxPixels: maxPixels) }
        .onDisappear { model.clear() }
        .accessibilityLabel("Saved screenshot")
    }
}

@MainActor
private struct CaptureCard: View {
    let entry: LibraryEntry
    let list: Bool
    let thumbnail: ThumbnailModel
    var body: some View {
        Group {
            if list {
                HStack(spacing: 14) {
                    CaptureThumbnail(url: entry.imageURL, maxPixels: 260, model: thumbnail)
                        .frame(width: 116, height: 72).clipShape(RoundedRectangle(cornerRadius: 8))
                    details
                    Spacer(minLength: 12)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }.padding(12)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    CaptureThumbnail(url: entry.imageURL, maxPixels: 480, model: thumbnail)
                        .frame(height: 140).clipped()
                    details.padding(12)
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.15)) }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.title).font(.headline).lineLimit(2)
                Spacer(minLength: 0)
                if entry.isStarred { Image(systemName: "star.fill").foregroundStyle(.yellow) }
            }
            HStack(spacing: 7) {
                Text(entry.record.appName).lineLimit(1)
                Text("·")
                Text(entry.record.capturedAt, style: .date).lineLimit(1)
            }.font(.caption).foregroundStyle(.secondary)
            if !entry.collectionName.isEmpty || !entry.tagNames.isEmpty {
                Text(([entry.collectionName] + entry.tagNames).filter { !$0.isEmpty }.joined(separator: "  ·  "))
                    .font(.caption2).foregroundStyle(Color.accentColor).lineLimit(1)
            }
            if let note = entry.record.note, !note.isEmpty {
                Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
private struct GalleryRoot: View {
    @ObservedObject var store: GalleryStore
    @ObservedObject var state: GalleryUIState
    private var scope: GalleryScope { state.scope }
    private var query: String { state.query }
    private var layout: GalleryLayout { state.layout }

    private var apps: [String] {
        Array(Set(store.entries.filter { !$0.isArchived }.map { $0.record.appName })).sorted()
    }
    private var collections: [String] {
        Array(Set(store.entries.filter { !$0.isArchived }.map { $0.collectionName }.filter { !$0.isEmpty })).sorted()
    }
    private var filtered: [LibraryEntry] {
        let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return store.entries.filter { entry in
            scope.includes(entry) && words.allSatisfy { entry.searchable.localizedCaseInsensitiveContains($0) }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            mainContent
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: 850, minHeight: 560)
        .sheet(item: $state.selected) { draft in
            CaptureDetail(draft: draft, didSave: { store.refresh() }, onClose: { state.selected = nil })
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(systemName: "bookmark.fill").font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("TraceMark").font(.system(size: 21, weight: .bold))
                    Text("YOUR VISUAL MEMORY").font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary).tracking(0.7)
                }
            }.padding(.bottom, 4)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach([GalleryScope.all, .favourites, .archived], id: \.self) { row($0) }
                    if !collections.isEmpty {
                        sectionLabel("COLLECTIONS")
                        ForEach(collections, id: \.self) { row(.collection($0)) }
                    }
                    if !apps.isEmpty {
                        sectionLabel("APPS")
                        ForEach(apps, id: \.self) { row(.app($0)) }
                    }
                }
            }
            Spacer(minLength: 0)
            Label("\(store.entries.count) saved captures", systemImage: "internaldrive")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 218)
        .background(.regularMaterial)
    }

    private func sectionLabel(_ value: String) -> some View {
        Text(value).font(.system(size: 10, weight: .semibold)).tracking(0.6)
            .foregroundStyle(.secondary).padding(.top, 13).padding(.bottom, 4)
    }

    private func row(_ item: GalleryScope) -> some View {
        Button {
            state.scope = item
        } label: {
            HStack(spacing: 9) {
                Image(systemName: item.icon).frame(width: 17)
                Text(item.title).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(store.entries.filter { item.includes($0) }.count)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 9).padding(.vertical, 8)
            .foregroundStyle(scope == item ? Color.accentColor : Color.primary)
            .background(scope == item ? Color.accentColor.opacity(0.13) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(scope.title).font(.largeTitle.bold())
                        Text("\(filtered.count) moments · Stored on this Mac")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                        .help("Refresh captures")
                    Picker("Layout", selection: $state.layout) {
                        Image(systemName: "square.grid.2x2").tag(GalleryLayout.grid)
                        Image(systemName: "list.bullet").tag(GalleryLayout.list)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 90)
                }
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search titles, apps, notes or tags", text: $state.query)
                        .textFieldStyle(.plain)
                    if !query.isEmpty {
                        Button { state.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }.padding(10)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
                if let error = store.error {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                if store.skipped > 0 {
                    Text("\(store.skipped) incomplete capture(s) could not be loaded. Original files were left untouched.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(23)
            Divider()
            if store.isLoading && store.entries.isEmpty {
                VStack { Spacer(); ProgressView("Loading captures…"); Spacer() }.frame(maxWidth: .infinity)
            } else if filtered.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "bookmark").font(.system(size: 48)).foregroundStyle(.secondary)
                    Text(query.isEmpty ? "Nothing here yet" : "No matching captures").font(.title2.bold())
                    Text(query.isEmpty ? "Capture a window with ⌥⇧M, then return here." : "Try a different keyword or collection.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Spacer()
                }.padding().frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    if layout == .grid {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 225, maximum: 360), spacing: 15)],
                                  alignment: .leading, spacing: 15) {
                            ForEach(filtered) { entry in
                                Button { state.select(entry) } label: {
                                    CaptureCard(entry: entry, list: false, thumbnail: state.thumbnail(for: entry, layout: .grid))
                                }
                                    .buttonStyle(.plain)
                            }
                        }.padding(23)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filtered) { entry in
                                Button { state.select(entry) } label: {
                                    CaptureCard(entry: entry, list: true, thumbnail: state.thumbnail(for: entry, layout: .list))
                                }
                                    .buttonStyle(.plain)
                            }
                        }.padding(23)
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
private struct CaptureDetail: View {
    @ObservedObject var draft: DetailDraft
    let didSave: () -> Void
    let onClose: () -> Void
    private var entry: LibraryEntry { draft.entry }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Capture details").font(.title2.bold())
                    Text(entry.record.appName + " · " + entry.record.capturedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Close") { onClose() }.keyboardShortcut(.cancelAction)
            }
            HStack(alignment: .top, spacing: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    CaptureThumbnail(url: entry.imageURL, maxPixels: 1400, model: draft.thumbnail, fill: false)
                        .frame(width: 395, height: 310)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("\(entry.record.imageWidth) × \(entry.record.imageHeight) px · JPEG")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button {
                            guard let id = entry.record.bundleID,
                                  let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id),
                                  NSWorkspace.shared.open(app) else {
                                draft.error = "The source app is not available on this Mac."
                                return
                            }
                        } label: { Label("Open source app", systemImage: "arrow.up.right.square") }
                        .disabled(entry.record.bundleID == nil)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([entry.imageURL])
                        } label: { Label("Reveal in Finder", systemImage: "folder") }
                    }
                    Text("Exact webpage and document reopening are planned for a later version.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Title").font(.caption.bold()).foregroundStyle(.secondary)
                    TextField("Title", text: $draft.title)
                    Text("Note · use macOS Dictation here").font(.caption.bold()).foregroundStyle(.secondary)
                    TextEditor(text: $draft.note).font(.body).frame(height: 110)
                        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.secondary.opacity(0.25)) }
                    Text("Collection").font(.caption.bold()).foregroundStyle(.secondary)
                    TextField("e.g. GATE", text: $draft.collection)
                    Text("Tags (comma separated)").font(.caption.bold()).foregroundStyle(.secondary)
                    TextField("revision, algorithms", text: $draft.tags)
                    Toggle("Favourite", isOn: $draft.starred)
                    Toggle("Archive", isOn: $draft.archived)
                }.frame(width: 260)
            }
            if let error = draft.error { Text(error).foregroundStyle(.red).font(.caption) }
            HStack {
                Text("Notes and organization stay on this Mac.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Save changes") { save() }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }.padding(24)
    }

    private func save() {
        do {
            let cleaned = draft.tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            try LibraryFiles.edit(entry, title: draft.title, note: draft.note, collection: draft.collection,
                                  tags: cleaned, starred: draft.starred, archived: draft.archived)
            didSave()
            onClose()
        } catch { draft.error = error.localizedDescription }
    }
}

@MainActor
final class GalleryWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let store = GalleryStore()
    private let uiState = GalleryUIState()
    var onClose: (() -> Void)?

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 720),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        super.init()
        window.title = "TraceMark Library"
        window.minSize = NSSize(width: 850, height: 560)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = NSHostingController(rootView: GalleryRoot(store: store, state: uiState))
        window.center()
    }

    func show() {
        store.refresh()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func refresh() { store.refresh() }

    func windowWillClose(_ notification: Notification) {
        // Drop the SwiftUI view and thumbnail state when the user closes the library.
        window.contentViewController = nil
        onClose?()
    }
}
