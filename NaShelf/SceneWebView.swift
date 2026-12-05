import SwiftUI
import WebKit
import UIKit
import CoreMotion

/// Cảnh kệ sách + na chạy bằng canvas trong WKWebView (cùng bộ khung video với my-bit).
/// File web nằm trong app (thư mục `web`), phục vụ qua scheme riêng `na://` để fetch() đọc được JSON.
struct SceneWebView: UIViewRepresentable {
    let model: NaModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let root = Bundle.main.resourceURL!.appendingPathComponent("web", isDirectory: true)
        cfg.setURLSchemeHandler(BundleSchemeHandler(root: root), forURLScheme: "na")
        cfg.suppressesIncrementalRendering = false

        let uc = cfg.userContentController
        uc.addUserScript(WKUserScript(source: "window.NA_NATIVE = true; window.NA_THEME = '\(model.theme)';",
                                      injectionTime: .atDocumentStart, forMainFrameOnly: true))
        uc.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "live")
        for name in ["haptic", "theme", "ui"] { uc.add(context.coordinator, name: name) }

        // 120 Hz trên màn ProMotion: WebKit mặc định giữ nhịp vẽ ~60/giây – tắt giới hạn đó nếu có
        Self.unlockHighFrameRate(cfg.preferences)

        let web = WKWebView(frame: .zero, configuration: cfg)
        web.isOpaque = false
        web.backgroundColor = Self.bg(model.theme)
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = false
        web.navigationDelegate = context.coordinator
        if #available(iOS 16.4, *) { web.isInspectable = true }
        context.coordinator.web = web
        model.web = web
        web.load(URLRequest(url: URL(string: "na://app/index.html")!))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let c = Self.bg(model.theme)
        if web.backgroundColor != c { web.backgroundColor = c }
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) { coordinator.stopMotion() }

    static func bg(_ theme: String) -> UIColor {
        theme == "light" ? UIColor(red: 0.984, green: 0.980, blue: 0.969, alpha: 1) : UIColor(red: 0.051, green: 0.051, blue: 0.055, alpha: 1)
    }

    static func unlockHighFrameRate(_ prefs: WKPreferences) {
        let sel = NSSelectorFromString("_setPreferPageRenderingUpdatesNear60FPSEnabled:")
        guard prefs.responds(to: sel), let m = class_getInstanceMethod(type(of: prefs), sel) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        let f = unsafeBitCast(method_getImplementation(m), to: Setter.self)
        f(prefs, sel, false)
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKScriptMessageHandlerWithReply, WKNavigationDelegate {
        weak var web: WKWebView?
        let model: NaModel
        private var maker: LivePhotoMaker?
        private var frames = 90
        private let motion = CMMotionManager()

        init(model: NaModel) { self.model = model }

        // nghiêng máy → cảnh trôi nhẹ theo chiều sâu (tắt khi bật Giảm chuyển động)
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { startMotion() }

        func startMotion() {
            guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive, !UIAccessibility.isReduceMotionEnabled else { return }
            motion.deviceMotionUpdateInterval = 1.0 / 30
            motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
                guard let g = m?.gravity else { return }
                MainActor.assumeIsolated {
                    self?.web?.evaluateJavaScript(String(format: "NaScene.tilt(%.4f,%.4f)", g.x, g.y))
                }
            }
        }

        func stopMotion() { motion.stopDeviceMotionUpdates() }

        func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.name {
            case "haptic":
                switch message.body as? String {
                case "land": Haptics.land()
                case "lamp": Haptics.lamp()
                default: Haptics.tap()
                }
            case "theme":
                if let t = message.body as? String, t != model.theme {
                    model.theme = t
                    UserDefaults.standard.set(t, forKey: "theme")
                    web?.backgroundColor = SceneWebView.bg(t)
                }
            case "ui":
                model.pokeChrome()
            default: break
            }
        }

        // Live Photo: web gửi từng khung JPEG → ghép video + ảnh tĩnh → lưu vào Ảnh
        func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
            guard let d = message.body as? [String: Any], let type = d["type"] as? String else { replyHandler(nil, "Sai dữ liệu"); return }
            switch type {
            case "begin":
                let w = (d["w"] as? Int) ?? 1170, h = (d["h"] as? Int) ?? 2532, fps = (d["fps"] as? Int) ?? 30
                frames = (d["n"] as? Int) ?? 90
                do { maker = try LivePhotoMaker(width: w, height: h, fps: fps); replyHandler("ok", nil) }
                catch { replyHandler(nil, error.localizedDescription) }
            case "frame":
                guard let maker, let b64 = d["b64"] as? String, let data = Data(base64Encoded: b64) else { replyHandler(nil, "Thiếu khung hình"); return }
                do {
                    try maker.add(jpeg: data)
                    model.frameDone((d["i"] as? Int) ?? 0, of: frames)
                    replyHandler("ok", nil)
                } catch { replyHandler(nil, error.localizedDescription) }
            case "done":
                guard let maker else { replyHandler(nil, "Chưa bắt đầu"); return }
                self.maker = nil
                Task {
                    do { try await maker.saveToPhotos(); replyHandler("ok", nil) }
                    catch { replyHandler(error.localizedDescription, nil) }
                }
            default:
                replyHandler(nil, "Không rõ lệnh")
            }
        }
    }
}

/// Phục vụ file trong thư mục `web` của app qua `na://app/...`
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    let root: URL
    init(root: URL) { self.root = root }

    private static let mime: [String: String] = [
        "html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "json": "application/json",
        "css": "text/css; charset=utf-8", "png": "image/png", "svg": "image/svg+xml",
    ]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let file = root.appendingPathComponent(String(path.dropFirst())).standardizedFileURL
        guard file.path.hasPrefix(root.standardizedFileURL.path), let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        let type = Self.mime[file.pathExtension.lowercased()] ?? "application/octet-stream"
        let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": type, "Content-Length": "\(data.count)", "Access-Control-Allow-Origin": "*"])!
        task.didReceive(resp)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
