// PlugBy — know when to plug in, before your MacBook runs low.
// MIT License
//
// Hover the menu bar icon to see how long until your chosen thresholds
// (up to 3 of 20 / 15 / 10 / 5 / 0 %) at your current usage, and the clock time
// you'll get there. Estimates use the battery's actual discharge current
// (time-weighted average), not just macOS's own time-to-empty.

import Cocoa
import IOKit
import IOKit.ps
import ServiceManagement

// Localization lives in Strings.swift (English default + 9 languages).

// MARK: - Battery reading -----------------------------------------------------

struct Reading {
    var percent: Int            // the % shown in the menu bar
    var onAC: Bool
    var charging: Bool
    var fullCapacity_mAh: Double?
    var voltage_mV: Double?
    var discharge_mA: Double?   // battery → system current (positive while discharging)
    var systemLoad_mW: Double?  // Apple Silicon PowerTelemetryData.SystemLoad (works on AC too)
    var systemTTE_min: Int?     // macOS's own estimate to 0%

    /// Current draw estimate in mA: real discharge current on battery, SystemLoad / voltage on AC.
    var load_mA: Double? {
        if !onAC, let d = discharge_mA, d > 50 { return d }
        if let p = systemLoad_mW, let v = voltage_mV, v > 1000 { return p / v * 1000 }
        return nil
    }
}

enum BatteryReader {
    static func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }

    static func signedCurrent(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber else { return nil }
        var x = n.int64Value
        if x > 32767 && x < 65536 { x -= 65536 }   // some machines report 16-bit two's complement
        return Double(x)
    }

    static func powerSource() -> (percent: Int, onAC: Bool, charging: Bool, tte: Int?)? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0
            let max = d[kIOPSMaxCapacityKey] as? Int ?? 100
            let pct = max > 0 ? Int((Double(cur) / Double(max) * 100).rounded()) : cur
            let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let charging = d[kIOPSIsChargingKey] as? Bool ?? false
            let tte = d[kIOPSTimeToEmptyKey] as? Int
            return (pct, onAC, charging, (tte ?? -1) > 0 ? tte : nil)
        }
        return nil
    }

    static func smartBattery() -> [String: Any]? {
        let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard svc != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(svc) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any] else { return nil }
        return dict
    }

    static func read() -> Reading? {
        guard let ps = powerSource() else { return nil }
        var r = Reading(percent: ps.percent, onAC: ps.onAC, charging: ps.charging,
                        fullCapacity_mAh: nil, voltage_mV: nil, discharge_mA: nil,
                        systemLoad_mW: nil, systemTTE_min: ps.tte)
        if let sb = smartBattery() {
            // Full-charge capacity in mAh. On Apple Silicon MaxCapacity is 100 (%), so prefer the raw value.
            // Newer macOS (seen on M5 Pro, macOS 27) keeps the mAh keys only inside "BatteryData".
            let bd = sb["BatteryData"] as? [String: Any] ?? [:]
            func mAh(_ k: String) -> Double? {
                guard let v = num(sb[k]) ?? num(bd[k]), v > 200 else { return nil }
                return v
            }
            r.fullCapacity_mAh = mAh("AppleRawMaxCapacity") ?? mAh("FullChargeCapacity")
                ?? mAh("NominalChargeCapacity") ?? mAh("MaxCapacity")
            r.voltage_mV = num(sb["Voltage"])
            if let a = signedCurrent(sb["Amperage"]), a < 0 { r.discharge_mA = -a }
            if let tel = sb["PowerTelemetryData"] as? [String: Any],
               let load = num(tel["SystemLoad"]), load > 300, load < 300_000 {
                r.systemLoad_mW = load
            }
        }
        return r
    }
}

// MARK: - Drain-rate estimator (time-weighted EMA) ----------------------------

final class Estimator {
    let tau: TimeInterval = 15 * 60          // weight roughly the last 15 minutes
    private(set) var ema_mA: Double?
    private(set) var lastAt: Date?
    private(set) var span: TimeInterval = 0  // how long we've been observing

    func add(_ mA: Double, at t: Date = Date()) {
        if let e = ema_mA, let lt = lastAt {
            let dt = max(0, t.timeIntervalSince(lt))
            if dt > 30 * 60 {                // long gap (sleep) → start over
                ema_mA = mA; span = 0
            } else {
                let a = 1 - exp(-dt / tau)
                ema_mA = e + a * (mA - e)
                span += dt
            }
        } else {
            ema_mA = mA
        }
        lastAt = t
    }

    var isFresh: Bool { lastAt.map { Date().timeIntervalSince($0) < 120 } ?? false }
}

// MARK: - Settings ------------------------------------------------------------

enum Prefs {
    static let options = [20, 15, 10, 5, 0]   // thresholds the user can pick
    static let defaults = [20, 10, 5]
    static let maxSelected = 3                // keeps the hover tooltip at 1–3 lines
    private static let key = "targets"

    static var targets: [Int] {
        get {
            let saved = (UserDefaults.standard.array(forKey: key) as? [Int])?.filter { options.contains($0) } ?? []
            return saved.isEmpty ? defaults : Array(Set(saved)).sorted(by: >)
        }
        set { UserDefaults.standard.set(Array(Set(newValue)).sorted(by: >), forKey: key) }
    }
}

// MARK: - Report text ---------------------------------------------------------

struct Report {
    var tooltip: [String]   // compact: one line per selected threshold
    var details: [String]   // shown when the icon is clicked

    static func line(target x: Int, percent p: Int, minutes: Double?) -> String {
        guard p > x else { return L.s(.reached, ["x": "\(x)"]) }
        guard let m = minutes else { return "\(x)%  —" }
        let at = L.clock(Date().addingTimeInterval(m * 60))
        return L.s(.until, ["x": "\(x)", "d": L.duration(m), "t": at])
    }

    static func make(_ r: Reading, _ est: Estimator, targets: [Int]) -> Report {
        let p = r.percent
        let ps = ["p": "\(p)"]

        if r.onAC && r.systemLoad_mW == nil {
            let msg = L.s(.onPowerUnplug)
            return Report(tooltip: [msg], details: [L.s(.onPower, ps), msg])
        }

        let header = r.onAC ? L.s(.headerAC, ps) : L.s(.headerBatt, ps)

        var rows: [String] = []
        var basis: String

        if let load = est.ema_mA, est.isFresh, let full = r.fullCapacity_mAh, load > 0 {
            let pctPerHour = load / full * 100
            rows = targets.map { line(target: $0, percent: p, minutes: Double(p - $0) / pctPerHour * 60) }
            basis = L.s(.avgDrain, ["r": L.decimal(pctPerHour)])
            if let v = r.voltage_mV { basis += " · " + L.decimal(load * v / 1_000_000) + " W" }
            if est.span < 3 * 60 { basis += " · " + L.s(.warming) }
        } else if !r.onAC, let tte = r.systemTTE_min, p > 0 {
            // Fallback: scale macOS's own time-to-empty linearly.
            rows = targets.map { line(target: $0, percent: p, minutes: Double(tte) * Double(p - $0) / Double(p)) }
            basis = L.s(.macosEst)
        } else {
            let msg = L.s(.measuring)
            return Report(tooltip: [msg], details: [header, msg])
        }

        let tip = r.onAC ? rows.map { "⚡︎ " + $0 } : rows   // mark "if unplugged" estimates
        return Report(tooltip: tip, details: [header] + rows + [basis])
    }
}

// MARK: - App -----------------------------------------------------------------

extension Notification.Name { static let powerChanged = Notification.Name("PlugBy.powerChanged") }

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private let est = Estimator()
    private var timer: Timer?
    private var last = Report(tooltip: [], details: [])

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = item.button {
            let img = NSImage(systemSymbolName: "powerplug", accessibilityDescription: "PlugBy")
                ?? NSImage(systemSymbolName: "hourglass", accessibilityDescription: "PlugBy")
            img?.isTemplate = true
            b.image = img
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu

        timer = Timer.scheduledTimer(timeInterval: 20, target: self, selector: #selector(tick),
                                     userInfo: nil, repeats: true)
        timer?.tolerance = 5

        // Refresh immediately on plug/unplug and % changes.
        NotificationCenter.default.addObserver(self, selector: #selector(tick), name: .powerChanged, object: nil)
        if let src = IOPSNotificationCreateRunLoopSource({ _ in
            NotificationCenter.default.post(name: .powerChanged, object: nil)
        }, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
        }
        tick()
    }

    @objc func tick() {
        guard let r = BatteryReader.read() else {
            item.button?.toolTip = L.s(.noInfo)
            return
        }
        if let l = r.load_mA { est.add(l) }
        last = Report.make(r, est, targets: Prefs.targets)
        item.button?.toolTip = last.tooltip.joined(separator: "\n")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        tick()
        menu.removeAllItems()
        for l in last.details {
            let mi = NSMenuItem(title: l, action: nil, keyEquivalent: "")
            mi.isEnabled = false
            menu.addItem(mi)
        }
        menu.addItem(.separator())

        // Threshold picker: up to 3 of 20/15/10/5/0 %
        let pick = NSMenuItem(title: L.s(.showUntil), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        let selected = Prefs.targets
        for x in Prefs.options {
            let title = x == 0 ? L.s(.empty) : "\(x)%"
            let mi = NSMenuItem(title: title, action: #selector(toggleTarget(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = x
            mi.state = selected.contains(x) ? .on : .off
            sub.addItem(mi)
        }
        sub.addItem(.separator())
        let hint = NSMenuItem(title: L.s(.pickUpTo, ["n": "\(Prefs.maxSelected)"]), action: nil, keyEquivalent: "")
        hint.isEnabled = false
        sub.addItem(hint)
        pick.submenu = sub
        menu.addItem(pick)

        // Language picker: System Default + supported languages (default: English)
        let langItem = NSMenuItem(title: L.s(.language), action: nil, keyEquivalent: "")
        let langMenu = NSMenu()
        let sys = NSMenuItem(title: L.s(.system), action: #selector(pickLanguage(_:)), keyEquivalent: "")
        sys.target = self
        sys.representedObject = L.systemCode
        sys.state = L.selected == L.systemCode ? .on : .off
        langMenu.addItem(sys)
        langMenu.addItem(.separator())
        for lang in L.all {
            let mi = NSMenuItem(title: lang.name, action: #selector(pickLanguage(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = lang.code
            mi.state = L.selected == lang.code ? .on : .off
            langMenu.addItem(mi)
        }
        langItem.submenu = langMenu
        menu.addItem(langItem)

        let login = NSMenuItem(title: L.s(.login), action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(NSMenuItem(title: L.s(.quit), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc func pickLanguage(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String else { return }
        L.selected = code
        tick()
    }

    @objc func toggleTarget(_ sender: NSMenuItem) {
        var t = Prefs.targets
        if let i = t.firstIndex(of: sender.tag) {
            guard t.count > 1 else { NSSound.beep(); return }      // keep at least one
            t.remove(at: i)
        } else {
            guard t.count < Prefs.maxSelected else { NSSound.beep(); return }
            t.append(sender.tag)
        }
        Prefs.targets = t
        tick()
    }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSSound.beep()
        }
    }
}

// Entry point. Built with -parse-as-library (see scripts/build.sh), so the main
// function can be @MainActor without MainActor.assumeIsolated (macOS 14+).
@main
enum PlugByMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate               // NSApplication.delegate is weak
        app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
        withExtendedLifetime(delegate) { app.run() }
    }
}
