import AVFoundation
import AVKit
import SwiftUI
import UIKit

@main
struct AMXProbeApp: App {
    var body: some Scene {
        WindowGroup {
            ProbeView()
        }
    }
}

struct ProbeView: View {
    @StateObject private var model = ProbeModel()
    @State private var showingPicker = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(model.status)
                    .font(.headline)
                    .multilineTextAlignment(.center)

                if let player = model.player {
                    VideoPlayer(player: player)
                        .frame(height: 240)
                }

                Button("Chọn video") {
                    showingPicker = true
                }
                .buttonStyle(.borderedProminent)

                HStack {
                    Button(model.isPlaying ? "Tạm dừng" : "Phát") {
                        model.togglePlayback()
                    }
                    .buttonStyle(.bordered)

                    Button("Dừng") {
                        model.stop()
                    }
                    .buttonStyle(.bordered)
                }
                .disabled(model.player == nil)

                Button("Kiểm tra đầu ra ngoài") {
                    model.reportExternalOutput()
                }
                .buttonStyle(.bordered)
            }
            .padding()
            .navigationTitle("AutoMedia X Probe")
            .sheet(isPresented: $showingPicker) {
                VideoPicker { url in
                    model.load(url)
                }
            }
        }
    }
}

@MainActor
final class ProbeModel: ObservableObject {
    @Published private(set) var player: AVPlayer?
    @Published private(set) var isPlaying = false
    @Published private(set) var status = "Chưa chọn video"

    func load(_ url: URL) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback)
            try session.setActive(true)
        } catch {
            status = "Lỗi âm thanh: \(error.localizedDescription)"
            return
        }

        let item = AVPlayerItem(url: url)
        item.allowedAudioSpatializationFormats = .monoStereoAndMultichannel

        let player = AVPlayer(playerItem: item)
        player.allowsExternalPlayback = true
        player.usesExternalPlaybackWhileExternalScreenIsActive = true

        self.player = player
        player.play()
        isPlaying = true
        status = "Đang phát: \(url.lastPathComponent)"
    }

    func togglePlayback() {
        guard let player else { return }

        if isPlaying {
            player.pause()
            isPlaying = false
            status = "Đã tạm dừng"
        } else {
            player.play()
            isPlaying = true
            status = "Đang phát"
        }
    }

    func stop() {
        player?.pause()
        player?.seek(to: .zero)
        isPlaying = false
        status = "Đã dừng"
    }

    func reportExternalOutput() {
        let screens = UIScreen.screens.count
        let external = player?.isExternalPlaybackActive == true
        status = "Màn hình: \(screens); đầu ra ngoài: \(external ? "có" : "chưa")"
    }
}

struct VideoPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(
        _ uiViewController: UIDocumentPickerViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let source = urls.first else { return }

            let accessed = source.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    source.stopAccessingSecurityScopedResource()
                }
            }

            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(source.lastPathComponent)

            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.copyItem(at: source, to: destination)
                onPick(destination)
            } catch {
                print("Không sao chép được video: \(error)")
            }
        }
    }
}
