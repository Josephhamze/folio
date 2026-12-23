#if os(macOS)
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

/// The window Folio opens on: the files opened lately, a click from opening again, and a button for any other.
struct Home: View {
    @Environment(\.openDocument) private var openDocument
    @State private var recents: [URL] = []
    @State private var isDefault = true
    @State private var askingToBeDefault = false
    @AppStorage("askedToBeDefault") private var askedToBeDefault = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                Text("Folio").font(.largeTitle.bold())
                Spacer()
                if !isDefault {
                    Button("Make Default PDF App", action: makeDefault).controlSize(.large)
                }
                CombineButton().controlSize(.large)
                Button("Open…") { NSDocumentController.shared.openDocument(nil) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            if recents.isEmpty {
                ContentUnavailableView("No Recent Files", systemImage: "doc.richtext",
                                       description: Text("PDFs you open show up here. You can also drop one on this window."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Recent").font(.headline).foregroundStyle(.secondary)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach(recents, id: \.self) { url in RecentFile(url: url) { open(url) } }
                    }
                }
            }
        }
        .padding(24)
        .frame(minWidth: 560, minHeight: 400)
        .dropDestination(for: URL.self) { urls, _ in
            let pdfs = urls.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .pdf) == true }
            pdfs.forEach(open)
            return !pdfs.isEmpty
        }
        .onAppear {
            recents = NSDocumentController.shared.recentDocumentURLs.filter { FileManager.default.fileExists(atPath: $0.path) }
            isDefault = Self.isDefault
            // The first time Folio finds it isn't the default, it asks to be, once.
            if !isDefault, !askedToBeDefault { askingToBeDefault = true; askedToBeDefault = true }
        }
        // The default can change in Finder's Get Info while Folio is in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in isDefault = Self.isDefault }
        .alert("Make Folio your default PDF app?", isPresented: $askingToBeDefault) {
            Button("Make Default", action: makeDefault)
            Button("Not Now", role: .cancel) {}
        } message: {
            Text("PDFs you open from Finder, Mail and other apps will open in Folio.")
        }
    }

    /// Whether PDFs open in Folio when they're opened from Finder.
    private static var isDefault: Bool {
        NSWorkspace.shared.urlForApplication(toOpen: .pdf).flatMap { Bundle(url: $0)?.bundleIdentifier } == Bundle.main.bundleIdentifier
    }

    /// Makes Folio the app PDFs open in. macOS may ask the person to confirm.
    private func makeDefault() {
        Task {
            do { try await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: .pdf) } catch { NSApp.presentError(error) }
            isDefault = Self.isDefault
        }
    }

    private func open(_ url: URL) {
        Task {
            do { try await openDocument(at: url) } catch { NSApp.presentError(error) }
        }
    }
}

/// Makes a new document of the PDFs and pictures chosen, in the order of their names.
struct CombineButton: View {
    @Environment(\.newDocument) private var newDocument

    var body: some View {
        Button("Combine Files…") {
            let panel = NSOpenPanel()
            (panel.allowedContentTypes, panel.allowsMultipleSelection) = ([.pdf, .image], true)
            (panel.message, panel.prompt) = (String(localized: "Choose the PDFs and pictures to make one PDF of"), String(localized: "Combine"))
            guard panel.runModal() == .OK else { return }
            let (doc, leftOut) = FolioDocument.combined(panel.urls.inOrder)
            if let doc {
                newDocument { doc }
                // It has something to save from the start, so closing it asks.
                NSDocumentController.shared.documents.last?.updateChangeCount(.changeDone)
            }
            guard !leftOut.isEmpty else { return }
            let alert = NSAlert()
            alert.messageText = FolioDocument.telling(leftOut)
            alert.runModal()
        }
    }
}

/// A recent file: its first page, its name and its folder. A click opens it.
struct RecentFile: View {
    let url: URL
    let open: () -> Void
    @State private var thumbnail: NSImage?
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            VStack(spacing: 6) {
                Image(nsImage: thumbnail ?? NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 150)
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                Text(url.deletingPathExtension().lastPathComponent)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text(url.deletingLastPathComponent().lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(hovering ? Color.primary.opacity(0.07) : .clear, in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(url.path)
        .contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
        .task {
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 120, height: 150), scale: 2, representationTypes: .thumbnail)
            thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
        }
    }
}
#endif
