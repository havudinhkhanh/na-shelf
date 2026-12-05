import SwiftUI
import WebKit
import UIKit

/// Cảnh kệ sách + na chạy bằng canvas trong WKWebView (cùng bộ khung video với my-bit).
/// File web nằm trong app (thư mục `web`), phục vụ qua scheme riêng `na://` để fetch() đọc được JSON.
struct SceneWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let root = Bundle.main.resourceURL!.appendingPathComponent("web", isDirectory: true)
        cfg.setURLSchemeHandler(BundleSchemeHandler(root: root), forURLScheme: "na")
        cfg.allowsInlineMediaPlayback = true
        cfg.suppressesIncrementalRendering = false

        let uc = cfg.userContentController
        let theme = UserDefaults.standard.string(forKey: "theme")
        if let theme {
            uc.addUserScript(WKUserScript(source: "window.NA_THEME = '\(theme)';", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        uc.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "live")
        uc.add(context.coordinator, name: "haptic")
        uc.add(context.coordinator, name: "theme")

        // 120 Hz trên màn ProMotion: WebKit mặc định giữ nhịp vẽ ~60/giây – tắt giới hạn đó nếu có
        Self.unlockHighFrameRate(cfg.preferences)

        let web = WKWebView(frame: .zero, configuration: cfg)
        web.isOpaque = false
        web.backgroundColor = UIColor(named: "LaunchBG")
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) { web.isInspectable = true }
        context.coordinator.web = web
        web.load(URLRequest(url: URL(string: "na://app/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func unlockHighFrameRate(_ prefs: WKPreferences) {
        let sel = NSSelectorFromString("_setPreferPageRenderingUpdatesNear60FPSEnabled:")
        guard prefs.responds(to: sel), let m = class_getInstanceMethod(type(of: prefs), sel) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        let f = unsafeBitCast(method_getImplementation(m), to: Setter.self)
        f(prefs, sel, false)
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKScriptMessageHandlerWithReply {
        weak var web: WKWebView?
        private var maker: LivePhotoMaker?
        private let haptic = UIImpactFeedbackGenerator(style: .soft)

        // chạm na → rung nhẹ · đổi nền → nhớ lại cho lần mở sau
        func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.name {
            case "haptic":
                haptic.impactOccurred(intensity: 0.7)
            case "theme":
                if let t = message.body as? String {
                    UserDefaults.standard.set(t, forKey: "theme")
                    web?.backgroundColor = t == "light" ? UIColor(red: 0.984, green: 0.980, blue: 0.969, alpha: 1) : UIColor(red: 0.051, green: 0.051, blue: 0.055, alpha: 1)
                }
            default: break
            }
        }

        // Live Photo: web gửi từng khung JPEG → ghép video + ảnh tĩnh → lưu vào Ảnh
        func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
            guard let d = message.body as? [String: Any], let type = d["type"] as? String else { replyHandler(nil, "Sai dữ liệu"); return }
            switch type {
            case "begin":
                let w = (d["w"] as? Int) ?? 1170, h = (d["h"] as? Int) ?? 2532, fps = (d["fps"] as? Int) ?? 30
                do { maker = try LivePhotoMaker(width: w, height: h, fps: fps); replyHandler("ok", nil) }
                catch { replyHandler(nil, error.localizedDescription) }
            case "frame":
                guard let maker, let b64 = d["b64"] as? String, let data = Data(base64Encoded: b64) else { replyHandler(nil, "Thiếu khung hình"); return }
                do { try maker.add(jpeg: data); replyHandler("ok", nil) } catch { replyHandler(nil, error.localizedDescription) }
            case "done":
                guard let maker else { replyHandler(nil, "Chưa bắt đầu"); return }
                self.maker = nil
                Task {
                    do { try await maker.saveToPhotos(); await MainActor.run { replyHandler("ok", nil) } }
                    catch { await MainActor.run { replyHandler(error.localizedDescription, nil) } }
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
