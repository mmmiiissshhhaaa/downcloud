import AppKit
import SwiftUI

@main
struct DownCloudApp: App {
    @StateObject private var downloader = Downloader(
        script: Bundle.main.url(forResource: "scdl", withExtension: "sh")!)

    var body: some Scene {
        MenuBarExtra {
            Panel(downloader: downloader)
        } label: {
            Image(nsImage: menuBarIcon())
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var downloader: Downloader
    @FocusState private var linkFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            entry
            status
            if !downloader.recent.isEmpty { recent }
            Divider()
            HStack {
                Spacer()
                Button("Quit") {
                    downloader.cancel()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.glass)
                .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 380)
        .onAppear {
            downloader.forgetMissingFiles()
            linkFocused = true
        }
    }

    private var entry: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Paste a track link").font(.headline)
            HStack(spacing: 8) {
                TextField("https://soundcloud.com/artist/track", text: $downloader.link)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .focused($linkFocused)
                    .onSubmit(download)
                Button("Download", action: download)
                    .buttonStyle(.glassProminent)
                    .tint(.orange)
                    .controlSize(.large)
                    .disabled(downloader.isBusy)
            }
            HStack {
                Text("Saves to \((downloader.folder.path as NSString).abbreviatingWithTildeInPath)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("Change folder", action: chooseFolder)
                    .buttonStyle(.glass)
                    .controlSize(.small)
                    .disabled(downloader.isBusy)
            }
        }
    }

    @ViewBuilder private var status: some View {
        switch downloader.phase {
        case .idle:
            EmptyView()
        case .downloading(let progress):
            card {
                HStack {
                    Text("Downloading…")
                    Spacer()
                    Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
                ProgressView(value: progress).tint(.orange)
            }
        case .converting:
            card {
                Text("Converting to MP3…")
                ProgressView().progressViewStyle(.linear).tint(.orange)
            }
        case .done(let track):
            card(tint: .green) {
                HStack {
                    Label("Saved", systemImage: "checkmark.circle.fill")
                    Spacer()
                    Button("Show in Finder") { reveal(track) }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                }
            }
            // Clears the message only; the MP3 and its Recent row stay.
            .modifier(SwipeToClear { withAnimation { downloader.phase = .idle } })
        case .failed(let title, let help):
            card(tint: .red) {
                Text(title).bold()
                Text(help)
                    .font(.callout)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent").font(.subheadline.bold()).foregroundStyle(.secondary)
            ForEach(downloader.recent.prefix(3)) { track in
                Divider()
                HStack(spacing: 10) {
                    Image(systemName: "music.note")
                        .frame(width: 32, height: 32)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title).lineLimit(1).truncationMode(.tail).help(track.title)
                        Text(track.meta).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { reveal(track) } label: { Image(systemName: "folder") }
                        .buttonStyle(.borderless)
                        .help("Show in Finder")
                        .accessibilityLabel("Show in Finder")
                }
                // Rows can be dragged straight into another app.
                .onDrag { NSItemProvider(contentsOf: track.url) ?? NSItemProvider() }
            }
        }
    }

    private func card(tint: Color? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .glassEffect(.regular.tint(tint?.opacity(0.25)), in: RoundedRectangle(cornerRadius: 12))
    }

    private func download() {
        Task { await downloader.start() }
    }

    private func reveal(_ track: Track) {
        NSWorkspace.shared.activateFileViewerSelecting([track.url])
    }

    private func chooseFolder() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.canCreateDirectories = true
        picker.directoryURL = downloader.folder
        picker.prompt = "Save here"
        NSApp.activate()
        if picker.runModal() == .OK, let url = picker.url {
            downloader.folder = url
        }
    }
}
