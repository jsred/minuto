import Foundation

enum Language: String, CaseIterable {
  case system
  case spanish = "es"
  case english = "en"
}

struct Localization {
  let language: Language
  private let bundle: Bundle
  let day: DateFormatter
  let shortDay: DateFormatter

  init(_ preference: String?, systemLanguage: String? = Bundle.main.preferredLocalizations.first) {
    language = preference.flatMap(Language.init(rawValue:)) ?? .system
    let locale: Locale
    if language != .system,
      let url = Bundle.main.url(forResource: language.rawValue, withExtension: "lproj"),
      let localized = Bundle(url: url)
    {
      bundle = localized
      locale = Locale(identifier: language.rawValue)
    } else {
      bundle = .main
      locale = Locale(identifier: systemLanguage ?? "es")
    }

    func formatter(_ template: String) -> DateFormatter {
      let formatter = DateFormatter()
      formatter.locale = locale
      formatter.setLocalizedDateFormatFromTemplate(template)
      return formatter
    }
    day = formatter("EEEEdMMMM")
    shortDay = formatter("EEEd")
  }

  subscript(key: String) -> String {
    bundle.localizedString(forKey: key, value: nil, table: nil)
  }

  func name(of language: Language) -> String {
    switch language {
    case .system: return self["System Default"]
    case .spanish: return "Español"
    case .english: return "English"
    }
  }
}
