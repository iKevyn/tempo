import SwiftUI
import ServiceManagement

// MARK: - Menu bar label

struct MenuLabel: View {
    @ObservedObject var store: WeatherStore
    var body: some View {
        if let c = store.current {
            HStack(spacing: 4) {
                Image(systemName: WMO.symbol(c.code, day: c.isDay))
                Text([WMO.short(c.code), "\(Int(c.temp.rounded()))°"].filter { !$0.isEmpty }.joined(separator: " "))
            }
        } else {
            Image(systemName: "cloud.sun")
        }
    }
}

// MARK: - Helpers

func deg(_ v: Double) -> String { "\(Int(v.rounded()))°" }

func tempColor(_ t: Double) -> Color {
    let stops: [(Double, (Double, Double, Double))] = [
        (0, (0.35, 0.55, 1.0)),
        (12, (0.30, 0.80, 0.95)),
        (20, (0.55, 0.90, 0.55)),
        (26, (1.0, 0.82, 0.25)),
        (32, (1.0, 0.52, 0.20)),
        (38, (0.95, 0.25, 0.25)),
    ]
    if t <= stops.first!.0 { let c = stops.first!.1; return Color(red: c.0, green: c.1, blue: c.2) }
    for i in 1..<stops.count where t <= stops[i].0 {
        let (a, x) = stops[i - 1], (b, y) = stops[i]
        let f = (t - a) / (b - a)
        return Color(red: x.0 + (y.0 - x.0) * f, green: x.1 + (y.1 - x.1) * f, blue: x.2 + (y.2 - x.2) * f)
    }
    let c = stops.last!.1; return Color(red: c.0, green: c.1, blue: c.2)
}

/// Sky gradient that follows condition + day/night (Apple Weather style).
struct Sky {
    let top: Color, bottom: Color, glow: Color
    static func for_(_ code: Int?, day: Bool) -> Sky {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        let code = code ?? 0
        let storm = [95, 96, 99].contains(code)
        let rain = (51...82).contains(code)
        let cloudy = [3, 45, 48].contains(code)
        if day {
            if storm { return Sky(top: c(0.18, 0.20, 0.30), bottom: c(0.36, 0.38, 0.50), glow: c(0.55, 0.50, 0.75)) }
            if rain { return Sky(top: c(0.25, 0.34, 0.47), bottom: c(0.47, 0.56, 0.67), glow: c(0.60, 0.72, 0.85)) }
            if cloudy { return Sky(top: c(0.38, 0.49, 0.62), bottom: c(0.62, 0.70, 0.80), glow: c(0.85, 0.88, 0.95)) }
            return Sky(top: c(0.13, 0.42, 0.88), bottom: c(0.42, 0.70, 0.98), glow: c(1.0, 0.85, 0.45))
        } else {
            if storm || rain { return Sky(top: c(0.07, 0.09, 0.16), bottom: c(0.20, 0.23, 0.33), glow: c(0.35, 0.40, 0.60)) }
            if cloudy { return Sky(top: c(0.10, 0.12, 0.19), bottom: c(0.24, 0.27, 0.36), glow: c(0.40, 0.44, 0.58)) }
            return Sky(top: c(0.03, 0.06, 0.18), bottom: c(0.13, 0.20, 0.42), glow: c(0.45, 0.50, 0.95))
        }
    }
}

struct SkyBackground: View {
    let sky: Sky
    var body: some View {
        ZStack {
            LinearGradient(colors: [sky.top, sky.bottom], startPoint: .top, endPoint: .bottom)
            // soft light blobs give the glass something to refract
            Circle().fill(sky.glow.opacity(0.55)).frame(width: 220).blur(radius: 70).offset(x: 110, y: -230)
            Circle().fill(sky.bottom.opacity(0.9)).frame(width: 260).blur(radius: 80).offset(x: -120, y: 140)
            Circle().fill(sky.glow.opacity(0.25)).frame(width: 200).blur(radius: 70).offset(x: 90, y: 300)
        }
        .animation(.easeInOut(duration: 0.8), value: sky.top)
    }
}

final class UIState: ObservableObject {
    @Published var settings = false
    @Published var query = ""
    @Published var results: [Place] = []
    @Published var searching = false
    @Published var loginItem = SMAppService.mainApp.status == .enabled
    var searchTask: Task<Void, Never>?
}

private let soft = Color.white.opacity(0.68)
private let rainBlue = Color(red: 0.55, green: 0.82, blue: 1)

// MARK: - Popover

struct PopoverView: View {
    @EnvironmentObject var store: WeatherStore
    @StateObject private var ui = UIState()

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(spacing: 10) {
                header
                if ui.settings {
                    SettingsPanel(ui: ui)
                        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                } else if let c = store.current {
                    hero(c)
                    hourly
                    daily
                } else if let e = store.error {
                    VStack(spacing: 12) {
                        Image(systemName: "location.slash").font(.system(size: 30, weight: .light))
                        Text(e).font(.callout).foregroundStyle(soft).multilineTextAlignment(.center)
                        Button("Escolher cidade") { withAnimation(.snappy) { ui.settings = true } }
                            .buttonStyle(.glass)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(.vertical, 80)
                }
            }
            .padding(12)
        }
        .foregroundStyle(.white)
        .frame(width: 320)
        .background(SkyBackground(sky: Sky.for_(store.current?.code, day: store.current?.isDay ?? true)).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    // header: city pill + glass buttons
    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                if store.useLocation { Image(systemName: "location.fill").font(.system(size: 9, weight: .semibold)) }
                Text(store.place?.name ?? "Tempo").font(.system(size: 13, weight: .semibold)).lineLimit(1)
            }
            .padding(.horizontal, 12).frame(height: 30)
            .glassEffect(.regular, in: .capsule)

            Spacer()

            if !ui.settings {
                GlassIcon(symbol: "arrow.clockwise", spinning: store.loading) { Task { await store.refresh() } }
                    .help(updatedText)
            }
            GlassIcon(symbol: ui.settings ? "xmark" : "slider.horizontal.3") {
                withAnimation(.snappy) { ui.settings.toggle() }
            }
        }
    }

    private var updatedText: String {
        guard let u = store.updated else { return "Atualizar" }
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        return "Atualizado às \(f.string(from: u))"
    }

    private func hero(_ c: Current) -> some View {
        let today = store.days.first
        return VStack(spacing: 0) {
            Text(deg(c.temp))
                .font(.system(size: 76, weight: .thin))
                .monospacedDigit()
                .padding(.leading, 18) // optical: balance the ° glyph
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            Text(WMO.text(c.code)).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.9))
            HStack(spacing: 10) {
                if let t = today { Text("Máx \(deg(t.max))   Mín \(deg(t.min))") }
            }
            .font(.system(size: 13, weight: .medium)).padding(.top, 2)
            Text("Sensação \(deg(c.feels))  ·  Umidade \(Int(c.humidity))%")
                .font(.system(size: 11)).foregroundStyle(soft).padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2).padding(.bottom, 8)
    }

    private var hourly: some View {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = store.tz
        let items = Array(store.hours.prefix(6))
        return GlassCard(title: "PRÓXIMAS HORAS", symbol: "clock") {
            HStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, h in
                    VStack(spacing: 6) {
                        Text(i == 0 ? "Agora" : "\(cal.component(.hour, from: h.date))h")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(i == 0 ? .white : soft)
                        VStack(spacing: 1) {
                            Image(systemName: WMO.symbol(h.code, day: h.isDay))
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 18))
                                .frame(height: 22)
                            Text(h.pop >= 20 ? "\(h.pop)%" : " ")
                                .font(.system(size: 9, weight: .bold)).foregroundStyle(rainBlue)
                        }
                        Text(deg(h.temp)).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var daily: some View {
        let lo = store.days.map(\.min).min() ?? 0
        let hi = store.days.map(\.max).max() ?? 1
        return GlassCard(title: "PRÓXIMOS 7 DIAS", symbol: "calendar") {
            VStack(spacing: 0) {
                ForEach(Array(store.days.enumerated()), id: \.element.id) { i, d in
                    if i > 0 { Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5) }
                    HStack(spacing: 8) {
                        Text(dayName(d.date, index: i))
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 40, alignment: .leading)
                        VStack(spacing: 0) {
                            Image(systemName: WMO.symbol(d.code, day: true))
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 15))
                            if d.pop >= 30 {
                                Text("\(d.pop)%").font(.system(size: 8, weight: .bold)).foregroundStyle(rainBlue)
                            }
                        }
                        .frame(width: 30, height: 30)
                        Text(deg(d.min)).font(.system(size: 13, weight: .medium)).foregroundStyle(soft)
                            .monospacedDigit().frame(width: 30, alignment: .trailing)
                        RangeBar(lo: lo, hi: hi, min: d.min, max: d.max, now: i == 0 ? store.current?.temp : nil)
                        Text(deg(d.max)).font(.system(size: 13, weight: .semibold))
                            .monospacedDigit().frame(width: 30, alignment: .trailing)
                    }
                    .frame(height: 34)
                }
            }
        }
    }

    private func dayName(_ d: Date, index: Int) -> String {
        if index == 0 { return "Hoje" }
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.timeZone = store.tz; f.dateFormat = "EEE"
        let s = f.string(from: d).replacingOccurrences(of: ".", with: "")
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}

// MARK: - Glass pieces

struct GlassCard<Content: View>: View {
    let title: String, symbol: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
            Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5)
            content
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .glassEffect(.clear.tint(.white.opacity(0.06)), in: .rect(cornerRadius: 22))
    }
}

struct GlassIcon: View {
    let symbol: String
    var spinning = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .symbolEffect(.rotate, isActive: spinning)
                .frame(width: 30, height: 30)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
    }
}

struct RangeBar: View {
    let lo, hi, min, max: Double
    let now: Double?
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let span = Swift.max(hi - lo, 1)
            let x0 = (min - lo) / span * w, x1 = (max - lo) / span * w
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.18))
                Capsule()
                    .fill(LinearGradient(colors: [tempColor(min), tempColor(max)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: Swift.max(x1 - x0, 5))
                    .offset(x: x0)
                if let n = now {
                    let x = (Swift.min(Swift.max(n, min), max) - lo) / span * w
                    Circle().fill(.white)
                        .shadow(color: .black.opacity(0.35), radius: 1.5)
                        .frame(width: 7, height: 7)
                        .offset(x: x - 3.5)
                }
            }
        }
        .frame(height: 5)
    }
}

// MARK: - Settings

struct SettingsPanel: View {
    @EnvironmentObject var store: WeatherStore
    @ObservedObject var ui: UIState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(soft)
                TextField("Buscar cidade", text: $ui.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit { if let f = ui.results.first { pick(f) } }
                    .onChange(of: ui.query) { _, q in search(q) }
                if ui.searching { ProgressView().controlSize(.mini) }
            }
            .padding(.horizontal, 14).frame(height: 36)
            .glassEffect(.regular, in: .capsule)

            VStack(spacing: 2) {
                Row(symbol: "location.fill", title: "Localização atual", subtitle: nil, checked: store.useLocation) {
                    store.useCurrentLocation(); close()
                }
                ForEach(ui.results, id: \.name) { p in
                    Row(symbol: "mappin", title: p.name, subtitle: p.detail, checked: false) { pick(p) }
                }
                if ui.results.isEmpty, !store.useLocation, let p = store.place {
                    Row(symbol: "mappin", title: p.name, subtitle: p.detail, checked: true) {}
                }
            }
            .padding(6)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))

            HStack {
                Toggle("Abrir ao iniciar o Mac", isOn: Binding(get: { ui.loginItem }, set: setLogin))
                    .toggleStyle(.switch).controlSize(.mini).font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, 14).frame(height: 40)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))

            HStack {
                Text("Dados: Open-Meteo").font(.system(size: 10)).foregroundStyle(.white.opacity(0.5))
                Spacer()
                Button("Sair") { NSApp.terminate(nil) }
                    .buttonStyle(.glass).controlSize(.small)
            }
            .padding(.leading, 6)
        }
    }

    private func search(_ q: String) {
        ui.searchTask?.cancel()
        let q = q.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { ui.results = []; ui.searching = false; return }
        ui.searchTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            ui.searching = true
            let r = (try? await API.search(q)) ?? []
            if Task.isCancelled { return }
            ui.results = r; ui.searching = false
        }
    }

    private func pick(_ p: Place) { store.choose(p); close() }
    private func close() {
        ui.query = ""; ui.results = []
        withAnimation(.snappy) { ui.settings = false }
    }
    private func setLogin(_ on: Bool) {
        do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() } catch {}
        ui.loginItem = SMAppService.mainApp.status == .enabled
    }
}

final class HoverState: ObservableObject { @Published var on = false }

struct Row: View {
    let symbol: String, title: String, subtitle: String?, checked: Bool
    let action: () -> Void
    @StateObject private var hover = HoverState()
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(soft).frame(width: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .medium))
                    if let s = subtitle, !s.isEmpty {
                        Text(s).font(.system(size: 10)).foregroundStyle(soft).lineLimit(1)
                    }
                }
                Spacer()
                if checked { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)) }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(hover.on ? 0.12 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.on = $0 }
    }
}
