import SwiftUI
import ServiceManagement

struct TempoApp: App {
    @StateObject private var store = WeatherStore.shared
    @StateObject private var mochi = MochiAware.shared

    init() {
        let ud = UserDefaults.standard
        if !ud.bool(forKey: "didSetupLogin") {
            try? SMAppService.mainApp.register()
            ud.set(true, forKey: "didSetupLogin")
        }
        WeatherStore.shared.start()
        MochiAware.shared.start()
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView().environmentObject(store)
        } label: {
            MenuLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

// TEMPO_PREVIEW=<dir> renders PNG previews (light + dark) and exits.
if let dir = ProcessInfo.processInfo.environment["TEMPO_PREVIEW"] {
    Task { @MainActor in
        let s = WeatherStore.shared
        if let city = ProcessInfo.processInfo.environment["TEMPO_CITY"],
           let p = try? await API.search(city).first {
            s.useLocation = false; s.place = p
        } else {
            s.useLocation = false
            s.place = Place(name: "São Paulo", lat: -23.55, lon: -46.63)
        }
        await s.refresh()
        if ProcessInfo.processInfo.environment["TEMPO_WINDOW"] != nil {
            // real window so Liquid Glass composites; caller captures it with screencapture -l
            let host = NSHostingView(rootView: PopoverView().environmentObject(s))
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
            w.contentView = host; w.level = .floating; w.center(); w.orderFrontRegardless()
            try? "\(w.windowNumber)".write(toFile: "\(dir)/wid", atomically: true, encoding: .utf8)
            try? await Task.sleep(nanoseconds: 7_000_000_000)
            exit(0)
        }
        for (name, scheme) in [("light", ColorScheme.light), ("dark", .dark)] {
            let v = PopoverView().environmentObject(s)
                .background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
                .environment(\.colorScheme, scheme)
            let r = ImageRenderer(content: v); r.scale = 2
            if let img = r.nsImage, let t = img.tiffRepresentation,
               let png = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
            }
        }
        exit(0)
    }
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    NSApp.run()
} else {
    TempoApp.main()
}
