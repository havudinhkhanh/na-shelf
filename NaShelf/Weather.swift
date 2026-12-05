import Foundation
import CoreLocation

/// Thời tiết hiện tại ở chỗ bạn (Open-Meteo, miễn phí, không cần khoá) → vẽ ngoài cửa sổ + na phản ứng
struct Wx: Equatable {
    enum Kind: String { case clear, partly, cloudy, fog, rain, storm, snow }
    var kind: Kind
    var isDay: Bool
    var temp: Double

    /// trời theo giờ máy khi chưa có / tắt thời tiết thật
    static var byClock: Wx {
        let h = Calendar.current.component(.hour, from: Date())
        return Wx(kind: .clear, isDay: h >= 6 && h < 18, temp: 28)
    }

    init(kind: Kind, isDay: Bool, temp: Double) { self.kind = kind; self.isDay = isDay; self.temp = temp }

    /// mã WMO → loại trời
    init(code: Int, isDay: Bool, temp: Double) {
        let k: Kind
        switch code {
        case 0: k = .clear
        case 1, 2: k = .partly
        case 3: k = .cloudy
        case 45, 48: k = .fog
        case 51...67, 80...82: k = .rain
        case 71...77, 85, 86: k = .snow
        case 95...99: k = .storm
        default: k = .cloudy
        }
        self.init(kind: k, isDay: isDay, temp: temp)
    }

    /// tâm trạng na theo trời
    var mood: String? {
        switch kind {
        case .storm: return "storm"
        case .rain: return "rain"
        default:
            if temp >= 33 { return "hot" }
            if temp <= 16 { return "cold" }
            return kind == .clear && isDay ? "sunny" : nil
        }
    }
}

@MainActor
final class WeatherService: NSObject, CLLocationManagerDelegate {
    static let shared = WeatherService()
    private let lm = CLLocationManager()
    private var lastFetch: Date?
    private var waiting: [(CLLocationCoordinate2D) -> Void] = []
    var onUpdate: ((Wx) -> Void)?
    private(set) var current: Wx?

    override init() {
        super.init()
        lm.delegate = self
        lm.desiredAccuracy = kCLLocationAccuracyReduced
        if let d = UserDefaults.standard.dictionary(forKey: "wx"), let k = d["k"] as? String, let kind = Wx.Kind(rawValue: k) {
            current = Wx(kind: kind, isDay: d["day"] as? Bool ?? true, temp: d["t"] as? Double ?? 28)
        }
    }

    /// làm mới nếu đã quá 30 phút
    func refresh(force: Bool = false) {
        guard NaSettings.shared.weather else { return }
        if !force, let t = lastFetch, Date().timeIntervalSince(t) < 1800 { return }
        lastFetch = Date()
        locate { [weak self] c in self?.fetch(c) }
    }

    private func locate(_ done: @escaping (CLLocationCoordinate2D) -> Void) {
        let fallback = CLLocationCoordinate2D(latitude: 10.776, longitude: 106.700)      // chưa cho vị trí → Sài Gòn
        switch lm.authorizationStatus {
        case .notDetermined:
            waiting.append(done); lm.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            if let l = lm.location, abs(l.timestamp.timeIntervalSinceNow) < 3600 { done(l.coordinate) }
            else { waiting.append(done); lm.requestLocation() }
        default:
            done(fallback)
        }
    }

    private func fetch(_ c: CLLocationCoordinate2D) {
        let url = URL(string: String(format: "https://api.open-meteo.com/v1/forecast?latitude=%.3f&longitude=%.3f&current=temperature_2m,weather_code,is_day&timezone=auto", c.latitude, c.longitude))!
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data, let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let cur = j["current"] as? [String: Any] else { return }
            let code = (cur["weather_code"] as? NSNumber)?.intValue ?? 0
            let day = ((cur["is_day"] as? NSNumber)?.intValue ?? 1) == 1
            let t = (cur["temperature_2m"] as? NSNumber)?.doubleValue ?? 28
            let wx = Wx(code: code, isDay: day, temp: t)
            Task { @MainActor in
                WeatherService.shared.current = wx
                UserDefaults.standard.set(["k": wx.kind.rawValue, "day": wx.isDay, "t": wx.temp], forKey: "wx")
                WeatherService.shared.onUpdate?(wx)
            }
        }.resume()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        Task { @MainActor in let w = self.waiting; self.waiting = []; w.forEach { $0(c) } }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in let w = self.waiting; self.waiting = []; w.forEach { $0(CLLocationCoordinate2D(latitude: 10.776, longitude: 106.700)) } }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard !self.waiting.isEmpty else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            case .notDetermined: break
            default: let w = self.waiting; self.waiting = []; w.forEach { $0(CLLocationCoordinate2D(latitude: 10.776, longitude: 106.700)) }
            }
        }
    }
}
