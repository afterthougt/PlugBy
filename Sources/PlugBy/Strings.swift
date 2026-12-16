// Localization for PlugBy.
// Default language is English. Users can switch in the menu: Language → …
// To add or fix a translation, edit the table below and open a PR.
// Placeholders: {x} threshold %, {d} duration, {t} clock time, {p} battery %, {r} drain rate, {n} count.

import Foundation

enum Key: String {
    case reached, until, onPowerUnplug, onPower, headerAC, headerBatt, avgDrain, warming
    case macosEst, measuring, noInfo, showUntil, empty, pickUpTo, login, quit, language, system
}

struct Lang {
    let code: String      // BCP-47, also used for number/date formatting
    let name: String      // native name shown in the menu
    let strings: [Key: String]
}

enum L {
    static let all: [Lang] = [en, ko, ja, zhHans, zhHant, de, fr, es, ptBR, it]
    static let defaultCode = "en"
    static let systemCode = "system"
    private static let prefKey = "language"

    // MARK: selection

    /// "system" or one of `all`'s codes. Defaults to English.
    static var selected: String {
        get { UserDefaults.standard.string(forKey: prefKey) ?? defaultCode }
        set { UserDefaults.standard.set(newValue, forKey: prefKey); cache = nil }
    }

    private static var cache: Lang?

    static var current: Lang {
        if let c = cache { return c }
        let code = selected == systemCode ? systemMatch() : selected
        let lang = all.first { $0.code == code } ?? en
        cache = lang
        return lang
    }

    /// Map the Mac's preferred language to one we support (else English).
    static func systemMatch() -> String {
        guard let pref = Locale.preferredLanguages.first else { return defaultCode }
        if pref.hasPrefix("zh-Hant") || pref.hasPrefix("zh-TW") || pref.hasPrefix("zh-HK") || pref.hasPrefix("zh-MO") {
            return "zh-Hant"
        }
        if pref.hasPrefix("zh") { return "zh-Hans" }
        if pref.hasPrefix("pt") { return "pt-BR" }
        let base = String(pref.prefix(2))
        return all.contains { $0.code == base } ? base : defaultCode
    }

    static var locale: Locale { Locale(identifier: current.code) }

    // MARK: lookup

    static func s(_ k: Key, _ args: [String: String] = [:]) -> String {
        var str = current.strings[k] ?? en.strings[k] ?? k.rawValue
        for (name, value) in args { str = str.replacingOccurrences(of: "{\(name)}", with: value) }
        return str
    }

    // MARK: formatting (follows the selected language, not the system)

    static func duration(_ minutes: Double) -> String {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute]
        f.unitsStyle = .abbreviated
        f.zeroFormattingBehavior = .dropLeading
        var cal = Calendar.current
        cal.locale = locale
        f.calendar = cal
        if minutes < 1 { return "<" + (f.string(from: 60) ?? "1m") }
        if minutes >= 24 * 60 { return (f.string(from: 24 * 3600) ?? "24h") + "+" }
        return f.string(from: TimeInterval(Int(minutes.rounded()) * 60)) ?? "\(Int(minutes.rounded()))m"
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }

    static func decimal(_ v: Double) -> String {
        String(format: "%.1f", locale: locale, v)
    }

    // MARK: tables

    static let en = Lang(code: "en", name: "English", strings: [
        .reached: "{x}%  reached",
        .until: "{x}%  in {d}  ·  {t}",
        .onPowerUnplug: "On power · unplug to estimate",
        .onPower: "On power ({p}%)",
        .headerAC: "On power · {p}% · if unplugged now (est.)",
        .headerBatt: "Battery {p}% · at current usage",
        .avgDrain: "Avg drain {r}%/h",
        .warming: "warming up",
        .macosEst: "Based on macOS estimate",
        .measuring: "Measuring…",
        .noInfo: "No battery info",
        .showUntil: "Show Time Until",
        .empty: "0% (empty)",
        .pickUpTo: "Pick up to {n}",
        .login: "Launch at Login",
        .quit: "Quit PlugBy",
        .language: "Language",
        .system: "System Default",
    ])

    static let ko = Lang(code: "ko", name: "한국어", strings: [
        .reached: "{x}%  도달함",
        .until: "{x}%까지 {d}  ·  {t}",
        .onPowerUnplug: "전원 연결됨 · 분리하면 계산 시작",
        .onPower: "전원 연결됨 ({p}%)",
        .headerAC: "전원 연결됨 · {p}% · 지금 분리하면 (추정)",
        .headerBatt: "배터리 {p}% · 현재 사용 패턴 기준",
        .avgDrain: "평균 소모 {r}%/h",
        .warming: "측정 초기",
        .macosEst: "macOS 추정치 기반",
        .measuring: "측정 중…",
        .noInfo: "배터리 정보를 읽을 수 없음",
        .showUntil: "표시할 구간",
        .empty: "0% (완전 방전)",
        .pickUpTo: "최대 {n}개 선택",
        .login: "로그인 시 자동 실행",
        .quit: "PlugBy 종료",
        .language: "언어",
        .system: "시스템 설정 따름",
    ])

    static let ja = Lang(code: "ja", name: "日本語", strings: [
        .reached: "{x}%  到達済み",
        .until: "{x}%まで {d}  ·  {t}",
        .onPowerUnplug: "電源接続中 · 外すと推定開始",
        .onPower: "電源接続中（{p}%）",
        .headerAC: "電源接続中 · {p}% · 今外した場合（推定）",
        .headerBatt: "バッテリー {p}% · 現在の使用状況",
        .avgDrain: "平均消費 {r}%/h",
        .warming: "計測初期",
        .macosEst: "macOSの推定値に基づく",
        .measuring: "計測中…",
        .noInfo: "バッテリー情報を取得できません",
        .showUntil: "残り時間を表示",
        .empty: "0%（空）",
        .pickUpTo: "最大{n}個まで",
        .login: "ログイン時に起動",
        .quit: "PlugBy を終了",
        .language: "言語",
        .system: "システム設定に従う",
    ])

    static let zhHans = Lang(code: "zh-Hans", name: "简体中文", strings: [
        .reached: "{x}%  已到达",
        .until: "距 {x}% 还有 {d}  ·  {t}",
        .onPowerUnplug: "已接通电源 · 拔下后开始估算",
        .onPower: "已接通电源（{p}%）",
        .headerAC: "已接通电源 · {p}% · 若现在拔下（估算）",
        .headerBatt: "电池 {p}% · 按当前用量",
        .avgDrain: "平均耗电 {r}%/小时",
        .warming: "预热中",
        .macosEst: "基于 macOS 估算",
        .measuring: "测量中…",
        .noInfo: "无法读取电池信息",
        .showUntil: "显示剩余时间至",
        .empty: "0%（耗尽）",
        .pickUpTo: "最多选择 {n} 项",
        .login: "登录时启动",
        .quit: "退出 PlugBy",
        .language: "语言",
        .system: "跟随系统",
    ])

    static let zhHant = Lang(code: "zh-Hant", name: "繁體中文", strings: [
        .reached: "{x}%  已到達",
        .until: "距 {x}% 還有 {d}  ·  {t}",
        .onPowerUnplug: "已接上電源 · 拔除後開始估算",
        .onPower: "已接上電源（{p}%）",
        .headerAC: "已接上電源 · {p}% · 若現在拔除（估算）",
        .headerBatt: "電池 {p}% · 依目前用量",
        .avgDrain: "平均耗電 {r}%/小時",
        .warming: "暖機中",
        .macosEst: "依據 macOS 估算",
        .measuring: "測量中…",
        .noInfo: "無法讀取電池資訊",
        .showUntil: "顯示剩餘時間至",
        .empty: "0%（耗盡）",
        .pickUpTo: "最多選擇 {n} 項",
        .login: "登入時啟動",
        .quit: "結束 PlugBy",
        .language: "語言",
        .system: "跟隨系統",
    ])

    static let de = Lang(code: "de", name: "Deutsch", strings: [
        .reached: "{x}%  erreicht",
        .until: "{x}%  in {d}  ·  {t}",
        .onPowerUnplug: "Am Netzteil · zum Schätzen abziehen",
        .onPower: "Am Netzteil ({p}%)",
        .headerAC: "Am Netzteil · {p}% · falls jetzt abgezogen (geschätzt)",
        .headerBatt: "Batterie {p}% · bei aktueller Nutzung",
        .avgDrain: "Ø Verbrauch {r}%/h",
        .warming: "Aufwärmphase",
        .macosEst: "Basierend auf macOS-Schätzung",
        .measuring: "Messung läuft…",
        .noInfo: "Keine Batterieinformationen",
        .showUntil: "Zeit anzeigen bis",
        .empty: "0% (leer)",
        .pickUpTo: "Bis zu {n} auswählen",
        .login: "Bei Anmeldung öffnen",
        .quit: "PlugBy beenden",
        .language: "Sprache",
        .system: "Systemsprache",
    ])

    static let fr = Lang(code: "fr", name: "Français", strings: [
        .reached: "{x}%  atteint",
        .until: "{x}%  dans {d}  ·  {t}",
        .onPowerUnplug: "Sur secteur · débranchez pour estimer",
        .onPower: "Sur secteur ({p}%)",
        .headerAC: "Sur secteur · {p}% · si débranché maintenant (est.)",
        .headerBatt: "Batterie {p}% · selon l’usage actuel",
        .avgDrain: "Conso. moy. {r}%/h",
        .warming: "calibrage",
        .macosEst: "D’après l’estimation de macOS",
        .measuring: "Mesure en cours…",
        .noInfo: "Infos batterie indisponibles",
        .showUntil: "Afficher le temps jusqu’à",
        .empty: "0% (vide)",
        .pickUpTo: "{n} au maximum",
        .login: "Ouvrir à la connexion",
        .quit: "Quitter PlugBy",
        .language: "Langue",
        .system: "Langue du système",
    ])

    static let es = Lang(code: "es", name: "Español", strings: [
        .reached: "{x}%  alcanzado",
        .until: "{x}%  en {d}  ·  {t}",
        .onPowerUnplug: "Conectado · desconecta para estimar",
        .onPower: "Conectado ({p}%)",
        .headerAC: "Conectado · {p}% · si lo desconectas ahora (est.)",
        .headerBatt: "Batería {p}% · según el uso actual",
        .avgDrain: "Consumo medio {r}%/h",
        .warming: "calibrando",
        .macosEst: "Según la estimación de macOS",
        .measuring: "Midiendo…",
        .noInfo: "Sin información de batería",
        .showUntil: "Mostrar tiempo hasta",
        .empty: "0% (vacía)",
        .pickUpTo: "Elige hasta {n}",
        .login: "Abrir al iniciar sesión",
        .quit: "Salir de PlugBy",
        .language: "Idioma",
        .system: "Idioma del sistema",
    ])

    static let ptBR = Lang(code: "pt-BR", name: "Português (Brasil)", strings: [
        .reached: "{x}%  atingido",
        .until: "{x}%  em {d}  ·  {t}",
        .onPowerUnplug: "Na tomada · desconecte para estimar",
        .onPower: "Na tomada ({p}%)",
        .headerAC: "Na tomada · {p}% · se desconectar agora (est.)",
        .headerBatt: "Bateria {p}% · com o uso atual",
        .avgDrain: "Consumo médio {r}%/h",
        .warming: "calibrando",
        .macosEst: "Com base na estimativa do macOS",
        .measuring: "Medindo…",
        .noInfo: "Sem informações da bateria",
        .showUntil: "Mostrar tempo até",
        .empty: "0% (vazia)",
        .pickUpTo: "Escolha até {n}",
        .login: "Abrir ao iniciar sessão",
        .quit: "Sair do PlugBy",
        .language: "Idioma",
        .system: "Idioma do sistema",
    ])

    static let it = Lang(code: "it", name: "Italiano", strings: [
        .reached: "{x}%  raggiunto",
        .until: "{x}%  tra {d}  ·  {t}",
        .onPowerUnplug: "Alimentato · scollega per stimare",
        .onPower: "Alimentato ({p}%)",
        .headerAC: "Alimentato · {p}% · se scollegato ora (stima)",
        .headerBatt: "Batteria {p}% · con l’uso attuale",
        .avgDrain: "Consumo medio {r}%/h",
        .warming: "calibrazione",
        .macosEst: "Basato sulla stima di macOS",
        .measuring: "Misurazione…",
        .noInfo: "Info batteria non disponibili",
        .showUntil: "Mostra tempo fino a",
        .empty: "0% (scarica)",
        .pickUpTo: "Scegli fino a {n}",
        .login: "Apri al login",
        .quit: "Esci da PlugBy",
        .language: "Lingua",
        .system: "Lingua di sistema",
    ])
}
