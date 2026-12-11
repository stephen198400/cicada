import Foundation

// MARK: - Languages

struct Lang: Equatable {
    let name: String
    let locale: String
    let code: String
}

let sourceLanguages: [Lang] = [
    .init(name: "English", locale: "en-US", code: "en"),
    .init(name: "中文", locale: "zh-CN", code: "zh-CN"),
]

let targetLanguages: [Lang] = [
    .init(name: "简体中文", locale: "zh-Hans", code: "zh-CN"),
    .init(name: "English", locale: "en", code: "en"),
]

func translationCode(forSystemLanguage id: String) -> String {
    Locale(identifier: id).language.languageCode?.identifier == "zh" ? "zh-CN" : "en"
}

func myLanguage(systemLanguages prefs: [String]) -> String {
    translationCode(forSystemLanguage: prefs.first { $0.hasPrefix("zh") } ?? prefs.first ?? "zh-Hans")
}

func followSystemTarget(source: String?, systemLanguages prefs: [String]) -> String {
    let mine = myLanguage(systemLanguages: prefs)
    guard let source, source == mine else { return mine }
    return prefs.map(translationCode(forSystemLanguage:)).first { $0 != mine }
        ?? (mine.hasPrefix("zh") ? "en" : "zh-CN")
}

func likelySourceLanguages(last: String?, systemLanguages prefs: [String]) -> [Lang] {
    var out: [Lang] = []
    func add(_ lang: Lang?) { if let lang, !out.contains(lang) { out.append(lang) } }
    add(sourceLanguages.first { $0.locale == last })
    for id in prefs {
        let code = translationCode(forSystemLanguage: id)
        add(sourceLanguages.first { $0.code == (code.hasPrefix("zh") ? "zh-CN" : code) })
    }
    add(sourceLanguages.first { $0.code == "en" })
    return out
}

func initialSourceLanguage(candidates: [Lang], last: String?, systemLanguages prefs: [String],
                           mine: Lang? = nil) -> Lang {
    if let mine { return mine }
    if let last, let lang = candidates.first(where: { $0.locale == last }) { return lang }
    let likely = likelySourceLanguages(last: last, systemLanguages: prefs)
    return likely.first(where: { candidates.contains($0) })
        ?? likely.first
        ?? candidates.first
        ?? sourceLanguages[0]
}

func speakLocale(forLanguage code: String) -> String {
    if code.hasPrefix("zh") { return "zh-CN" }
    return sourceLanguages.first { $0.code == code }?.locale ?? "en-US"
}

func targetName(_ code: String) -> String {
    targetLanguages.first(where: { $0.code == code })?.name
        ?? Locale.current.localizedString(forIdentifier: code) ?? code
}

func joiner(for code: String) -> String {
    (code.hasPrefix("zh") || code == "ja") ? "" : " "
}

