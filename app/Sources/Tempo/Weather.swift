import Foundation
import CoreLocation
import AppKit
import SwiftUI

// MARK: - Models

struct Place: Codable, Equatable {
    var name: String
    var lat: Double
    var lon: Double
    var detail: String?
}

struct Current {
    let temp: Double
    let feels: Double
    let code: Int
    let isDay: Bool
    let humidity: Double
    let wind: Double
}

struct Hour: Identifiable {
    let id = UUID()
    let date: Date
    let temp: Double
    let code: Int
    let isDay: Bool
    let pop: Int
}

struct Day: Identifiable {
    let id = UUID()
    let date: Date
    let code: Int
    let min: Double
    let max: Double
    let pop: Int
}

// MARK: - WMO codes

enum WMO {
    static func symbol(_ c: Int, day: Bool) -> String {
        switch c {
        case 0: return day ? "sun.max.fill" : "moon.stars.fill"
        case 1: return day ? "sun.max.fill" : "moon.fill"
        case 2: return day ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55: return "cloud.drizzle.fill"
        case 56, 57, 66, 67: return "cloud.sleet.fill"
        case 61, 63: return "cloud.rain.fill"
        case 65, 82: return "cloud.heavyrain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 80, 81: return day ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    /// Rótulo curto pra barra de menu, ao lado do ícone.
    static func short(_ c: Int) -> String {
        switch c {
        case 0, 1: return "Limpo"
        case 2: return "Poucas nuvens"
        case 3: return "Nublado"
        case 45, 48: return "Névoa"
        case 51, 53, 55: return "Garoa"
        case 56, 57: return "Garoa gelada"
        case 61: return "Chuva fraca"
        case 63: return "Chuva"
        case 65: return "Chuva forte"
        case 66, 67: return "Chuva gelada"
        case 71, 73, 75, 77, 85, 86: return "Neve"
        case 80: return "Pancada leve"
        case 81: return "Pancada"
        case 82: return "Temporal"
        case 95: return "Trovoada"
        case 96, 99: return "Granizo"
        default: return ""
        }
    }

    static func text(_ c: Int) -> String {
        switch c {
        case 0: return "Céu limpo"
        case 1: return "Quase limpo"
        case 2: return "Parcialmente nublado"
        case 3: return "Nublado"
        case 45, 48: return "Neblina"
        case 51, 53, 55: return "Garoa"
        case 56, 57: return "Garoa congelante"
        case 61: return "Chuva fraca"
        case 63: return "Chuva"
        case 65: return "Chuva forte"
        case 66, 67: return "Chuva congelante"
        case 71, 73, 75, 77: return "Neve"
        case 80: return "Pancadas leves"
        case 81: return "Pancadas de chuva"
        case 82: return "Temporal"
        case 85, 86: return "Neve"
        case 95: return "Trovoadas"
        case 96, 99: return "Trovoadas com granizo"
        default: return "—"
        }
    }
}

// MARK: - Open-Meteo

private struct OMResponse: Decodable {
    let utc_offset_seconds: Int
    let current: OMCurrent
    let hourly: OMHourly
    let daily: OMDaily
}
private struct OMCurrent: Decodable {
    let time: String
    let temperature_2m: Double
    let apparent_temperature: Double
    let weather_code: Int
    let is_day: Int
    let relative_humidity_2m: Double
    let wind_speed_10m: Double
}
private struct OMHourly: Decodable {
    let time: [String]
    let temperature_2m: [Double?]
    let weather_code: [Int?]
    let is_day: [Int?]
    let precipitation_probability: [Int?]
}
private struct OMDaily: Decodable {
    let time: [String]
    let weather_code: [Int?]
    let temperature_2m_max: [Double?]
    let temperature_2m_min: [Double?]
    let precipitation_probability_max: [Int?]
}
private struct GeoResponse: Decodable {
    struct R: Decodable { let name: String; let latitude: Double; let longitude: Double; let admin1: String?; let country: String? }
    let results: [R]?
}

enum API {
    struct Bundle { let current: Current; let hours: [Hour]; let days: [Day]; let tz: TimeZone }

    static func forecast(_ p: Place) async throws -> Bundle {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(p.lat)),
            .init(name: "longitude", value: String(p.lon)),
            .init(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day,relative_humidity_2m,wind_speed_10m"),
            .init(name: "hourly", value: "temperature_2m,weather_code,is_day,precipitation_probability"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "7"),
        ]
        let (data, _) = try await URLSession.shared.data(from: c.url!)
        let r = try JSONDecoder().decode(OMResponse.self, from: data)
        let tz = TimeZone(secondsFromGMT: r.utc_offset_seconds) ?? .current

        let hf = DateFormatter(); hf.locale = Locale(identifier: "en_US_POSIX"); hf.timeZone = tz; hf.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let df = DateFormatter(); df.locale = hf.locale; df.timeZone = tz; df.dateFormat = "yyyy-MM-dd"

        let cur = Current(temp: r.current.temperature_2m, feels: r.current.apparent_temperature,
                          code: r.current.weather_code, isDay: r.current.is_day == 1,
                          humidity: r.current.relative_humidity_2m, wind: r.current.wind_speed_10m)

        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let now = hf.date(from: r.current.time) ?? Date()
        let hourStart = cal.dateInterval(of: .hour, for: now)?.start ?? now
        var hours: [Hour] = []
        for (i, t) in r.hourly.time.enumerated() {
            guard let d = hf.date(from: t), d >= hourStart,
                  let temp = r.hourly.temperature_2m[i], let code = r.hourly.weather_code[i] else { continue }
            hours.append(Hour(date: d, temp: temp, code: code, isDay: (r.hourly.is_day[i] ?? 1) == 1,
                              pop: r.hourly.precipitation_probability[i] ?? 0))
            if hours.count == 24 { break }
        }

        var days: [Day] = []
        for (i, t) in r.daily.time.enumerated() {
            guard let d = df.date(from: t), let mn = r.daily.temperature_2m_min[i], let mx = r.daily.temperature_2m_max[i] else { continue }
            days.append(Day(date: d, code: r.daily.weather_code[i] ?? 3, min: mn, max: mx,
                            pop: r.daily.precipitation_probability_max[i] ?? 0))
        }
        return Bundle(current: cur, hours: hours, days: days, tz: tz)
    }

    static func search(_ q: String) async throws -> [Place] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: q), .init(name: "count", value: "6"),
                        .init(name: "language", value: "pt"), .init(name: "format", value: "json")]
        let (data, _) = try await URLSession.shared.data(from: c.url!)
        let r = try JSONDecoder().decode(GeoResponse.self, from: data)
        return (r.results ?? []).map {
            Place(name: $0.name, lat: $0.latitude, lon: $0.longitude,
                  detail: [$0.admin1, $0.country].compactMap { $0 }.joined(separator: ", "))
        }
    }
}

// MARK: - Location

final class Locator: NSObject, CLLocationManagerDelegate {
    private let m = CLLocationManager()
    private var cont: CheckedContinuation<CLLocation, Error>?

    struct Denied: Error {}

    override init() {
        super.init()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    @MainActor
    func locate() async throws -> CLLocation {
        if let c = cont { c.resume(throwing: CancellationError()); cont = nil }
        return try await withCheckedThrowingContinuation { c in
            cont = c
            switch m.authorizationStatus {
            case .notDetermined: m.requestWhenInUseAuthorization()
            case .denied, .restricted: finish(.failure(Denied()))
            default: m.requestLocation()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
                self?.finish(.failure(URLError(.timedOut)))
            }
        }
    }

    private func finish(_ r: Result<CLLocation, Error>) {
        guard let c = cont else { return }
        cont = nil
        c.resume(with: r)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard cont != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: break
        case .denied, .restricted: finish(.failure(Denied()))
        default: manager.requestLocation()
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        if let l = locs.last { finish(.success(l)) }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.failure(error))
    }

    static func cityName(_ l: CLLocation) async -> String? {
        let p = try? await CLGeocoder().reverseGeocodeLocation(l, preferredLocale: Locale(identifier: "pt_BR")).first
        return p?.locality ?? p?.subAdministrativeArea ?? p?.administrativeArea
    }
}

// MARK: - Store

@MainActor
final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()

    @Published var place: Place?
    @Published var useLocation: Bool
    @Published var current: Current?
    @Published var hours: [Hour] = []
    @Published var days: [Day] = []
    @Published var tz: TimeZone = .current
    @Published var loading = false
    @Published var error: String?
    @Published var updated: Date?

    private let locator = Locator()
    private var timer: Timer?
    private let ud = UserDefaults.standard

    init() {
        useLocation = ud.object(forKey: "useLocation") as? Bool ?? true
        if let d = ud.data(forKey: "place"), let p = try? JSONDecoder().decode(Place.self, from: d) { place = p }
    }

    func start() {
        Task { await refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { _ in
            Task { @MainActor in await WeatherStore.shared.refresh() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                await WeatherStore.shared.refresh()
            }
        }
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        if useLocation {
            do {
                let l = try await locator.locate()
                let name = await Locator.cityName(l) ?? place?.name ?? "Aqui"
                setPlace(Place(name: name, lat: l.coordinate.latitude, lon: l.coordinate.longitude, detail: nil))
            } catch {
                if place == nil {
                    self.error = error is Locator.Denied
                        ? "Sem acesso à localização. Escolha uma cidade."
                        : "Não achei sua localização. Escolha uma cidade."
                    return
                }
            }
        }
        guard let p = place else { error = "Escolha uma cidade."; return }
        do {
            let b = try await API.forecast(p)
            current = b.current; hours = b.hours; days = b.days; tz = b.tz
            updated = Date(); error = nil
        } catch {
            if current == nil { self.error = "Sem conexão. Tentando de novo em breve." }
        }
    }

    func choose(_ p: Place) {
        useLocation = false
        ud.set(false, forKey: "useLocation")
        setPlace(p)
        Task { await refresh() }
    }

    func useCurrentLocation() {
        useLocation = true
        ud.set(true, forKey: "useLocation")
        Task { await refresh() }
    }

    private func setPlace(_ p: Place) {
        place = p
        if let d = try? JSONEncoder().encode(p) { ud.set(d, forKey: "place") }
    }
}
