import UIKit
import WebKit
import AVKit
import AVFoundation
#if CAR_VIDEO
import CarPlay
#endif

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        #if !CAR_VIDEO
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = PlayerScreen()
        window?.makeKeyAndVisible()
        #endif
        return true
    }
}

#if CAR_VIDEO
final class PhoneScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let host = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: host)
        window?.rootViewController = PlayerScreen()
        window?.makeKeyAndVisible()
    }
    func sceneDidEnterBackground(_ scene: UIScene) { PlayerScreen.current?.stop() }
}
#endif

final class PlayerScreen: UIViewController, WKNavigationDelegate, UITextFieldDelegate {
    static weak var current: PlayerScreen?
    static var supportsVideo: Bool? { didSet { current?.refresh() } }
    private let status = UILabel()
    private let query = UITextField()
    private let content = UIView()
    private var browser: WKWebView?
    private var movie: AVPlayerViewController?
    private var observation: NSKeyValueObservation?
    private var consent = false
    private var note = "Đỗ xe an toàn trước khi phát."
    private var savedID: String?
    private var routeLabel: String {
        #if CAR_VIDEO
        guard let supported = Self.supportsVideo else { return "27  •  Chưa có phiên ứng dụng CarPlay" }
        return supported ? "27  •  Xe báo hỗ trợ video" : "27  •  Xe không báo hỗ trợ video"
        #else
        return "Classic  •  iPhone và AirPlay"
        #endif
    }
    func refresh() { status.text = routeLabel + "\n" + note }
    func button(_ title: String, _ action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .boldSystemFont(ofSize: 14)
        b.backgroundColor = UIColor(white: 0.18, alpha: 1)
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }
    override func viewDidLoad() {
        super.viewDidLoad()
        Self.current = self
        view.backgroundColor = UIColor(white: 0.055, alpha: 1)
        let title = UILabel()
        title.text = "AutoMedia X   /   05"
        title.font = .boldSystemFont(ofSize: 21)
        title.textColor = .white
        let route = AVRoutePickerView()
        if #available(iOS 13.0, *) { route.prioritizesVideoDevices = true }
        route.tintColor = .cyan
        route.widthAnchor.constraint(equalToConstant: 48).isActive = true
        let top = UIStackView(arrangedSubviews: [title, button("  Dừng  ", #selector(stop)), route])
        top.spacing = 8
        status.font = .systemFont(ofSize: 13)
        status.numberOfLines = 3
        status.textColor = .cyan
        query.borderStyle = .roundedRect
        query.backgroundColor = .white
        query.textColor = .black
        query.attributedPlaceholder = NSAttributedString(string: "Tìm hoặc dán link YouTube", attributes: [.foregroundColor: UIColor.darkGray])
        query.autocorrectionType = .no
        query.autocapitalizationType = .none
        query.returnKeyType = .search
        query.delegate = self
        let go = button("YouTube", #selector(search))
        go.backgroundColor = UIColor(red: 0.8, green: 0.08, blue: 0.14, alpha: 1)
        let buttons = UIStackView(arrangedSubviews: [go, button("Thử 30 giây", #selector(test))])
        buttons.distribution = .fillEqually
        buttons.spacing = 10
        let stack = UIStackView(arrangedSubviews: [top, status, query, buttons, content])
        stack.axis = .vertical
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -6),
            query.heightAnchor.constraint(equalToConstant: 41)
        ])
        status.setContentHuggingPriority(.required, for: .vertical)
        NotificationCenter.default.addObserver(self, selector: #selector(background(_:)), name: UIApplication.didEnterBackgroundNotification, object: nil)
        refresh()
    }
    @objc private func background(_ n: Notification) { stop() }
    private func clear() {
        observation = nil
        movie?.player?.pause()
        movie?.player = nil
        movie?.willMove(toParent: nil)
        movie?.view.removeFromSuperview()
        movie?.removeFromParent()
        movie = nil
        browser?.navigationDelegate = nil
        browser?.stopLoading()
        browser?.loadHTMLString("", baseURL: nil)
        browser?.removeFromSuperview()
        browser = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    @objc func stop() {
        consent = false
        clear()
        note = "Đã dừng."
        refresh()
    }
    private func start(_ action: @escaping () -> Void) {
        view.endEditing(true)
        guard UIApplication.shared.applicationState == .active else { return }
        if Self.supportsVideo == false { stop(); return }
        if consent { action(); return }
        let ask = UIAlertController(title: "Xe đã đỗ an toàn?", message: "Chỉ dùng khi đỗ. Bấm Dừng trước khi lái xe.", preferredStyle: .alert)
        ask.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        ask.addAction(UIAlertAction(title: "Đã đỗ", style: .default) { [weak self] _ in
            guard let self, UIApplication.shared.applicationState == .active, Self.supportsVideo != false else { return }
            self.consent = true
            action()
        })
        present(ask, animated: true)
    }
    private func attach(_ v: UIView) {
        v.frame = content.bounds
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        content.addSubview(v)
    }
    @objc func test() { start { [weak self] in self?.playTest() } }
    private func playTest() {
        clear()
        guard let url = Bundle.main.url(forResource: "check", withExtension: "mp4") else {
            note = "Thiếu clip thử trong gói."; refresh(); return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { note = "Không mở được âm thanh."; refresh(); return }
        let player = AVPlayer(url: url)
        player.allowsExternalPlayback = true
        let vc = AVPlayerViewController()
        vc.allowsPictureInPicturePlayback = false
        vc.player = player
        movie = vc
        addChild(vc)
        attach(vc.view)
        vc.didMove(toParent: self)
        observation = player.observe(\.isExternalPlaybackActive, options: [.initial, .new]) { [weak self] p, _ in
            DispatchQueue.main.async {
                guard let self, self.movie?.player === p else { return }
                self.note = p.isExternalPlaybackActive ? "Đang phát ngoài. Kiểm tra hình trên xe." : "Chưa phát video ngoài. Chọn AirPlay ở trên."
                self.refresh()
            }
        }
        player.play()
    }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { search(); return true }
    @objc func search() { start { [weak self] in self?.openYouTube() } }
    static func videoID(_ raw: String) -> String? {
        guard let u = URLComponents(string: raw), let host = u.host?.lowercased(),
              ["http","https"].contains(u.scheme?.lowercased() ?? "") else { return nil }
        let parts = u.path.split(separator: "/").map(String.init)
        var id: String?
        if host == "youtu.be" { id = parts.first }
        else if ["www.youtube.com","youtube.com","m.youtube.com","music.youtube.com"].contains(host) {
            if u.path == "/watch" { id = u.queryItems?.first { $0.name == "v" }?.value }
            else if parts.count == 2, ["shorts","live","embed"].contains(parts[0]) { id = parts[1] }
        }
        guard let id, id.count == 11, id.range(of: "^[a-zA-Z0-9_-]{11}$", options: .regularExpression) != nil else { return nil }
        return id
    }
    private func openYouTube() {
        let raw = (query.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var u = URLComponents(string: "https://m.youtube.com/")!
        if let id = Self.videoID(raw) {
            savedID = id
            u.path = "/watch"
            u.queryItems = [URLQueryItem(name: "v", value: id)]
        } else if raw.lowercased().hasPrefix("http") {
            note = "Hãy dán liên kết YouTube của một video."; refresh(); return
        } else if !raw.isEmpty {
            u.path = "/results"
            u.queryItems = [URLQueryItem(name: "search_query", value: raw)]
        }
        guard let url = u.url else { return }
        clear()
        let config = WKWebViewConfiguration()
        config.allowsAirPlayForMediaPlayback = true
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = false
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        browser = web
        web.navigationDelegate = self
        attach(web)
        note = "Chọn video, bấm phát rồi chọn AirPlay."
        refresh()
        web.load(URLRequest(url: url))
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failure(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failure(error) }
    private func failure(_ error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { note = error.localizedDescription; refresh() }
    }
    func fromCar(test: Bool) {
        guard consent, Self.supportsVideo == true, UIApplication.shared.applicationState == .active else {
            note = "Mở ứng dụng và xác nhận đã đỗ trên iPhone."; refresh(); return
        }
        if test { playTest() }
        else if let id = savedID {
            query.text = "https://youtu.be/" + id
            openYouTube()
        } else { note = "Dán link video trên iPhone rồi bấm YouTube."; refresh() }
    }
}
#if CAR_VIDEO
final class CarScene: UIResponder, CPTemplateApplicationSceneDelegate, CPSessionConfigurationDelegate {
    private var session: CPSessionConfiguration?
    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController) {
        let config = CPSessionConfiguration(delegate: self)
        session = config
        #if COMPAT_SDK
        // Use the documented iOS 27 property only when exposed by the running OS.
        let videoSupported: Bool
        if #available(iOS 27.0, *), config.responds(to: NSSelectorFromString("supportsVideoPlayback")) {
            videoSupported = (config.value(forKey: "supportsVideoPlayback") as? NSNumber)?.boolValue ?? false
        } else {
            videoSupported = false
        }
        #else
        let videoSupported = config.supportsVideoPlayback
        #endif
        PlayerScreen.supportsVideo = videoSupported
        var rows: [CPListItem] = []
        if videoSupported {
            for (name, test) in [("Thử hình 30 giây", true), ("Mở lại link YouTube", false)] {
                let row = CPListItem(text: name, detailText: "Xác nhận đã đỗ trên iPhone trước")
                row.handler = { _, done in PlayerScreen.current?.fromCar(test: test); done() }
                rows.append(row)
            }
        } else {
            PlayerScreen.current?.stop()
            let row = CPListItem(text: "Xe chưa hỗ trợ video", detailText: nil)
            row.isEnabled = false
            rows.append(row)
        }
        let stop = CPListItem(text: "Dừng", detailText: nil)
        stop.handler = { _, done in PlayerScreen.current?.stop(); done() }
        rows.append(stop)
        let list = CPListTemplate(title: "AutoMedia X", sections: [CPListSection(items: rows)])
        controller.setRootTemplate(list, animated: false, completion: nil)
    }
    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didDisconnectInterfaceController controller: CPInterfaceController) {
        PlayerScreen.current?.stop()
        PlayerScreen.supportsVideo = nil
        session = nil
    }
}
#endif
