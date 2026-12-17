import UIKit
import AVFoundation
import SwiftUI
import WebKit
import AVKit
import Combine
#if CAR_VIDEO
import CarPlay
#endif

enum Topic: String, CaseIterable, Identifiable {
    case youtube = "YouTube", music = "Nhạc", films = "Phim"
    var id: String { rawValue }
    var query: String {
        switch self {
        case .youtube: return "Việt Nam du lịch 4K"
        case .music: return "nhạc Việt official music video"
        case .films: return "phim trailer chính thức"
        }
    }
}

struct Clip: Identifiable {
    let id: String
    let title: String
    let channel: String
}

@MainActor final class Catalog: ObservableObject {
    static let shared = Catalog()
    @Published var key = ""
    @Published var topic: Topic = .youtube
    @Published var carVideo: Bool?
    var diagnostic: String {
        #if CAR_VIDEO
        switch carVideo {
        case .some(true): return "Xe báo hỗ trợ video · chưa xác nhận có hình"
        case .some(false): return "Phiên CarPlay không hỗ trợ video"
        case nil: return "Chưa nhận phiên CarPlay Video"
        }
        #else
        return "Bản iPhone · chưa kiểm tra được màn hình xe"
        #endif
    }
    @Published var term = ""
    @Published var results = [Clip]()
    @Published var selected: Clip?
    @Published var status = "Đỗ xe an toàn trước khi thử."
    @Published var busy = false
    @Published var foreground = false
    @Published var searches = [String]()
    private let session = URLSession(configuration: .ephemeral)

    struct Search: Decodable {
        struct Row: Decodable {
            struct ID: Decodable { let videoId: String }
            let id: ID
        }
        let items: [Row]
    }
    struct Details: Decodable {
        struct Row: Decodable {
            struct Info: Decodable { let title, channelTitle: String }
            struct Flags: Decodable { let madeForKids, embeddable: Bool? }
            let id: String
            let snippet: Info
            let status: Flags
        }
        let items: [Row]
    }
    struct APIError: LocalizedError {
        let code: Int
        var errorDescription: String? { "YouTube HTTP \(code) · Kiểm tra khóa, API và hạn mức." }
    }
    private func get<T: Decodable>(_ path: String, _ params: [String:String]) async throws -> T {
        guard var u = URLComponents(string: "https://www.googleapis.com/youtube/v3/" + path) else { throw URLError(.badURL) }
        u.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = u.url else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue(key.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "X-Goog-Api-Key")
        req.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else { throw APIError(code: http.statusCode) }
        return try JSONDecoder().decode(T.self, from: data)
    }
    func search(_ query: String) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !busy, !q.isEmpty, !key.isEmpty else { return }
        busy = true
        defer { busy = false }
        term = q
        results = []
        selected = nil
        status = "Đang tìm trên YouTube…"
        do {
            let found: Search = try await get("search", ["part":"snippet","q":q,"type":"video","videoEmbeddable":"true","videoSyndicated":"true","maxResults":"8","safeSearch":"strict"])
            let ids = found.items.map { $0.id.videoId }
            guard !ids.isEmpty else { status = "Không có kết quả."; return }
            let details: Details = try await get("videos", ["part":"snippet,status","id":ids.joined(separator:",")])
            results = ids.compactMap { id -> Clip? in
                guard id.range(of:"^[a-zA-Z0-9_-]{11}$",options:.regularExpression) != nil,
                      let item = details.items.first(where: { $0.id == id }),
                      item.status.embeddable == true, item.status.madeForKids == false else { return nil }
                return Clip(id:id, title:item.snippet.title, channel:item.snippet.channelTitle)
            }
            searches = Array(([q] + searches.filter { $0 != q }).prefix(3))
            status = results.isEmpty ? "Không có video đủ điều kiện nhúng." : "YouTube · \(results.count) video"
        } catch { status = error.localizedDescription }
    }
    func select(_ clip: Clip) {
        guard carVideo != false else { status = "Xe không hỗ trợ video"; return }
        guard foreground else { status = "Mở AutoMedia X trên iPhone khi đã đỗ."; return }
        selected = clip
        status = "YouTube · Bấm phát nếu video chưa chạy."
    }
    func pick(_ choice: Topic) async {
        guard foreground, !busy else { return }
        topic = choice
        term = choice.query
        if key.isEmpty { openOfficial() }
        else { await search(term) }
    }
    func openOfficial() {
        var u = URLComponents(string:"https://www.youtube.com/results")
        u?.queryItems = [URLQueryItem(name:"search_query",value:term)]
        guard let url = u?.url else { return }
        selected = nil
        UIApplication.shared.open(url, options:[.universalLinksOnly:true]) { ok in
            if !ok { self.status = "Không mở được ứng dụng YouTube." }
        }
    }
}

// Only the official YouTube embed. No stream extraction or custom transport.
struct YouTubePlayer: UIViewRepresentable {
    let clip: Clip
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsAirPlayForMediaPlayback = true
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = false
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame:.zero, configuration:config)
        if let url = URL(string:"https://www.youtube.com/embed/\(clip.id)?playsinline=1&autoplay=1&controls=1"),
           let bundle = Bundle.main.bundleIdentifier {
            var req = URLRequest(url:url)
            req.setValue("https://\(bundle.lowercased())/", forHTTPHeaderField:"Referer")
            web.load(req)
        }
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {}
    static func dismantleUIView(_ web: WKWebView, coordinator: ()) {
        web.pauseAllMediaPlayback(completionHandler:nil)
        web.stopLoading()
    }
}
struct Routes: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = true
        view.tintColor = .systemBlue
        view.accessibilityLabel = "Chọn màn hình AirPlay"
        return view
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
@main struct AMXApp: App {
    var body: some Scene { WindowGroup { Panel() } }
}
@MainActor struct Panel: View {
    @ObservedObject private var m = Catalog.shared
    @Environment(\.scenePhase) private var phase
    @FocusState private var typing: Bool
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("AutoMedia X").font(.headline)
                Spacer()
                Text("AirPlay")
                Routes().frame(width:48,height:48)
            }
            if let clip = m.selected {
                YouTubePlayer(clip:clip).id(clip.id)
                    .frame(minWidth:200,minHeight:200,maxHeight:280)
                Button("Đóng video") { m.selected = nil }
            }
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Text(m.diagnostic).font(.footnote).foregroundStyle(.secondary)
                    HStack {
                        ForEach(Topic.allCases) { choice in
                            Button(choice.rawValue) {
                                typing = false
                                Task { await m.pick(choice) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(m.topic == choice ? Color.red : Color.indigo)
                        }
                    }.disabled(m.busy)
                    Text("YouTube · " + m.term).font(.headline)
                    TextField("Tìm video YouTube",text:$m.term)
                        .textFieldStyle(.roundedBorder).focused($typing)
                        .onSubmit { run() }
                    Button(m.key.isEmpty ? "Tìm trong ứng dụng YouTube" : "Tìm video") { run() }
                        .buttonStyle(.borderedProminent)
                        .disabled(m.busy || m.term.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    Text(m.status).font(.subheadline)
                    ForEach(m.results) { clip in
                        Button { typing = false; m.select(clip) } label: {
                            VStack(alignment:.leading) {
                                Text(clip.title).multilineTextAlignment(.leading)
                                Text(clip.channel).foregroundStyle(.secondary).font(.caption)
                            }
                        }
                        Divider()
                    }
                    DisclosureGroup("Tìm trong AutoMedia X · khóa API") {
                        SecureField("YouTube Data API v3",text:$m.key)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder).disabled(m.busy)
                        Text("Khóa chỉ giữ trong phiên. Từ khóa và yêu cầu phát được gửi đến Google/YouTube. Chỉ dùng khi đỗ an toàn.").font(.caption)
                    }
                    Link("Điều khoản YouTube",destination:URL(string:"https://www.youtube.com/t/terms")!)
                    Link("Quyền riêng tư Google",destination:URL(string:"https://policies.google.com/privacy")!)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }.padding()
        .onChange(of: phase, initial:true) { _, state in
            m.foreground = state == .active
            if state == .background { m.selected = nil }
        }
    }
    private func run() {
        typing = false
        if m.key.isEmpty { m.openOfficial() }
        else { Task { await m.search(m.term) } }
    }
}

#if CAR_VIDEO
@available(iOS 27.0, *)
@MainActor final class CarScene: UIResponder, CPTemplateApplicationSceneDelegate, CPSessionConfigurationDelegate {
    private let model = Catalog.shared
    private var session: CPSessionConfiguration?
    private var root: CPListTemplate?
    private var observer: AnyCancellable?

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController) {
        session = CPSessionConfiguration(delegate: self)
        model.carVideo = session?.supportsVideoPlayback
        let page = CPListTemplate(title: "AutoMedia X · YouTube", sections: sections())
        root = page
        controller.setRootTemplate(page, animated: false, completion: nil)
        observer = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self else { return }
            self.root?.updateSections(self.sections())
        }
    }

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didDisconnectInterfaceController controller: CPInterfaceController) {
        observer = nil
        root = nil
        model.carVideo = nil
        session = nil
        model.selected = nil
    }

    private func sections() -> [CPListSection] {
        func hint(_ title: String) -> [CPListSection] {
            let row = CPListItem(text: title, detailText: "Chỉ sử dụng khi đã đỗ xe")
            row.isEnabled = false
            return [CPListSection(items: [row])]
        }
        guard session?.supportsVideoPlayback == true else { return hint("Xe chưa hỗ trợ video CarPlay") }
        guard model.foreground else { return hint("Mở AutoMedia X trên iPhone khi đã đỗ") }
        guard !model.key.isEmpty else { return hint("Cần khóa YouTube trên iPhone") }
        if model.busy { return hint("Đang tìm trên YouTube…") }
        let menu = Topic.allCases.map { choice -> CPListItem in
            let row = CPListItem(text: choice.rawValue, detailText: choice.query)
            row.handler = { [weak self] _, done in
                done()
                Task { @MainActor in
                    guard let self, self.session?.supportsVideoPlayback == true, !self.model.key.isEmpty else { return }
                    await self.model.pick(choice)
                }
            }
            return row
        }
        var rows: [CPListItem] = []
        for clip in model.results {
            let row = CPListItem(text: clip.title, detailText: clip.channel)
            row.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .zero, duration: .invalid)
            row.handler = { [weak self] _, done in
                defer { done() }
                guard let self, self.session?.supportsVideoPlayback == true else { return }
                self.model.select(clip)
            }
            rows.append(row)
        }
        for query in model.searches {
            let row = CPListItem(text: "Tìm lại · " + query, detailText: "YouTube")
            row.handler = { [weak self] _, done in
                done()
                Task { @MainActor in
                    guard let self, self.session?.supportsVideoPlayback == true, self.model.foreground else { return }
                    await self.model.search(query)
                }
            }
            rows.append(row)
        }
        var output = [CPListSection(items: menu)]
        if !rows.isEmpty { output.append(CPListSection(items: rows)) }
        return output
    }
}
#endif
