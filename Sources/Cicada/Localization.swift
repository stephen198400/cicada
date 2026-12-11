import Foundation
import os

func L(_ value: String.LocalizationValue) -> String { String(localized: value) }

let uiLocale: Locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "zh-Hans")

let uiIsChinese: Bool = (Bundle.main.preferredLocalizations.first ?? "zh").hasPrefix("zh")

private let dateFormatters = OSAllocatedUnfairLock(initialState: [String: DateFormatter]())

func dateText(_ date: Date, _ template: String) -> String {
    dateFormatters.withLock { cache in
        if let f = cache[template] { return f.string(from: date) }
        let f = DateFormatter()
        f.locale = uiLocale
        f.setLocalizedDateFormatFromTemplate(template)
        cache[template] = f
        return f.string(from: date)
    }
}

let appDisplayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? L("ListenMe")
