// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

@MainActor func languageTests() async {
    /// "%@", "%1$@", "%d" → the kinds in the order of the arguments.
    func placeholders(_ text: String) -> [String] {
        let pattern = try! NSRegularExpression(pattern: "%(?:([0-9]+)\\$)?([@d])")
        var next = 0
        return pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match -> (Int, String) in
            let number = Range(match.range(at: 1), in: text).flatMap { Int(text[$0]) }
            next += 1
            return (number ?? next, String(text[Range(match.range(at: 2), in: text)!]))
        }.sorted { $0.0 < $1.0 }.map { "\($0.0)\($0.1)" }
    }
    func catalog(_ name: String) throws -> [String: [String: String]] {
        let url = repository.appendingPathComponent("Resources/\(name).xcstrings")
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        return (root["strings"] as! [String: [String: Any]]).mapValues { entry in
            (entry["localizations"] as? [String: [String: Any]] ?? [:]).compactMapValues { ($0["stringUnit"] as? [String: Any])?["value"] as? String }
        }
    }

    await test("40 languages, each named in itself") {
        equal(Set(Loc.supported), ["en", "uk", "ru", "de", "fr", "es", "es-419", "it", "pt-BR", "pt-PT", "nl", "pl", "cs", "sk", "sl", "hr", "hu", "ro", "bg", "el",
                                   "tr", "sv", "da", "nb", "fi", "et", "lv", "lt", "ca", "ja", "ko", "zh-Hans", "zh-Hant", "vi", "th", "id", "ms", "hi", "ar", "he"])
        equal(Loc.supported.count, 40)
        equal(Set(AppLanguage.all.map(\.ownName)).count, 40, "all names differ")
        equal(AppLanguage.de.ownName, "Deutsch"); equal(AppLanguage.ja.ownName, "日本語"); equal(AppLanguage.uk.ownName, "Українська")
    }
    await test("every text is translated into every language and keeps its substitutions") {
        for (table, languages, keys) in [("Localizable", Loc.supported, try quoted(after: "\\bL\\(").union(SupportNetwork.all.compactMap(\.note))),
                                         ("Journal", Loc.journalLanguages, try quoted(after: "\\bJ\\(")), ("InfoPlist", Loc.supported, ["NSBluetoothAlwaysUsageDescription"])] {
            let texts = try catalog(table)
            equal(Set(texts.keys).symmetricDifference(keys), [], "\(table): used in the code and in the catalog")
            for (key, values) in texts {
                equal(Set(values.keys), Set(languages), "\(table): \(key)")
                for (language, value) in values {
                    expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "\(language): \(key)")
                    if table != "InfoPlist" { equal(placeholders(value), placeholders(key), "\(language): \(key)") }
                    if language != "en", key.count > 24, !key.contains("©") { expect(value != key, "\(language), not translated: \(key)") }
                }
            }
        }
    }
    await test("what's new: every version in all 40 languages, CHANGELOG.md says the same in English") {
        defer { Loc.apply(.system) }
        let all = VersionNews.load(), english = all.compactMap { $0.stories["en"] }
        let changes = try String(contentsOf: repository.appendingPathComponent("CHANGELOG.md"), encoding: .utf8)
        let lines = changes.components(separatedBy: .newlines).filter { !$0.isEmpty && !$0.hasPrefix("# ") }
        equal(lines, zip(all, english).flatMap { ["## " + $0.version, $1.intro] + $1.points.map { "- **\($0.title)** \($0.text)" } })
        equal(all.map(\.version), ["2.6.3", "2.6.2", "2.6.1", "2.6", "2.5", "2.4", "2.3", "2.2", "2.1", "2.0", "1.0"])
        equal(all.first?.version, try String(contentsOf: repository.appendingPathComponent("VERSION"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))
        func texts(_ story: VersionNews.Story) -> [String] { [story.intro] + story.points.flatMap { [$0.title, $0.text] } }
        for (news, original) in zip(all, english) {
            equal(Set(news.stories.keys), Set(Loc.supported), news.version)
            for (language, story) in news.stories {
                let place = "\(news.version), \(language)"
                equal(story.points.count, original.points.count, place)
                for (text, source) in zip(texts(story), texts(original)) {
                    expect(!text.isEmpty && text == text.trimmingCharacters(in: .whitespacesAndNewlines), place)
                    // Caffeine is the same word in Vietnamese.
                    if language != "en", source != "Caffeine." { expect(text != source, "\(place), not translated: \(source)") }
                    // The first letter gives a line its direction.
                    if ["ar", "he"].contains(language) { expect(text.first(where: \.isLetter).map { Loc.isRightToLeft(String($0)) } == true, "\(place): \(text)") }
                }
            }
            for language in AppLanguage.all {
                Loc.apply(language)
                equal(news.story?.intro, news.stories[language.rawValue]?.intro, language.rawValue)
            }
        }
    }
    await test("the built app has all of it") {
        for language in Loc.supported {
            let folder = Bundle(path: Loc.resources.path(forResource: language, ofType: "lproj") ?? "")
            expect(folder != nil, language)
            let start = folder?.localizedString(forKey: "Start", value: "?", table: "Localizable") ?? "?"
            expect(start != "?", language)
        }
    }
    await test("the language of the system and its variants") {
        for (system, ours) in ["zh-TW": "zh-Hant", "zh-HK": "zh-Hant", "zh-Hant-HK": "zh-Hant", "zh-CN": "zh-Hans", "zh-Hans-SG": "zh-Hans", "zh-Hans-TW": "zh-Hans",
                               "es-MX": "es-419", "es-AR": "es-419", "es-US": "es-419", "es-419": "es-419", "es-ES": "es", "es": "es",
                               "pt-AO": "pt-PT", "pt-PT": "pt-PT", "pt-MZ": "pt-PT", "pt-BR": "pt-BR", "pt": "pt-BR",
                               "no": "nb", "nb-NO": "nb", "nn-NO": "nb", "uk-UA": "uk", "ru-UA": "ru", "en-GB": "en", "de-AT": "de", "fr-CA": "fr", "iw": "he"] {
            equal(Loc.resolve(.system, preferred: [system]), ours, system)
        }
        equal(Loc.resolve(.system, preferred: ["ka-GE", "de-DE"]), "de", "the next language of the user")
        equal(Loc.resolve(.system, preferred: ["ka-GE"]), "en", "otherwise English")
        equal(Loc.resolve(.ru, preferred: ["en-US"]), "ru")
    }
    await test("\"Same as the system\": each of the 40 languages is found, and the one of this Mac is shown") {
        for language in Loc.supported { equal(Loc.resolve(.system, preferred: [language, "en"]), language) }
        let global = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String] ?? []
        equal(Loc.systemLanguages(), global, "as in System Settings")
        Loc.apply(.de)
        equal(L("Sleep"), "Ruhezustand")
        Loc.apply(.system)
        let expected = global.lazy.compactMap(Loc.match).first ?? "en"
        equal(Loc.code, expected)
        let start = Bundle(path: Loc.resources.path(forResource: expected, ofType: "lproj") ?? "")?.localizedString(forKey: "Start", value: "?", table: "Localizable") ?? "?"
        equal(L("Start").replacingOccurrences(of: "\u{200F}", with: ""), start)
    }
    await test("the journal: four languages, otherwise English") {
        for (language, journal) in ["ru": "ru", "uk": "uk", "en": "en", "es": "es", "es-419": "es", "de": "en", "ar": "en", "ja": "en"] {
            equal(Loc.journalCode(for: language), journal, language)
        }
    }
    await test("the journal goes back seven days and no further") {
        let text = "2026-12-01 10:00:00  a\nmore of a\n2026-12-10 09:59:59  b\n2026-12-10 10:00:00  c\nmore of c\n2026-12-11 08:00:00  d\n"
        equal(EventLog.lines(of: text, since: "2026-12-10 10:00:00"), "2026-12-10 10:00:00  c\nmore of c\n2026-12-11 08:00:00  d\n")
        equal(EventLog.lines(of: text, since: "2026-11-01 00:00:00"), text); equal(EventLog.lines(of: text, since: "2026-12-12 00:00:00"), ""); equal(EventLog.lines(of: "", since: "2026-12-12 00:00:00"), "")
        let file = EventLog.shared.prepareFile(), aside = file.deletingLastPathComponent().appendingPathComponent("Night Off (old).log")
        journal("a line of now")
        let lately = try String(contentsOf: file, encoding: .utf8)
        try Data(("2020-01-01 00:00:00  long ago\nand more of it\n" + lately).utf8).write(to: file)
        try Data("older still".utf8).write(to: aside)
        EventLog.shared.tidy()
        let kept = try String(contentsOf: file, encoding: .utf8)
        equal(kept, lately); expect(kept.hasSuffix("a line of now\n") && !FileManager.default.fileExists(atPath: aside.path))
    }
    await test("plural forms and units by the rules of the language") {
        func words(_ seconds: Int, _ code: String) -> String { Fmt.words(seconds, locale: Loc.locale(for: code)) }
        equal([60, 120, 300].map { words($0, "ru") }, ["1 минута", "2 минуты", "5 минут"])
        equal([60, 120, 300].map { words($0, "uk") }, ["1 хвилина", "2 хвилини", "5 хвилин"])
        equal([60, 120, 300].map { words($0, "pl") }, ["1 minuta", "2 minuty", "5 minut"])
        equal([60, 120].map { words($0, "en") }, ["1 minute", "2 minutes"])
        equal(Fmt.exact(5400, locale: Loc.locale(for: "ru")).replacingOccurrences(of: "\u{a0}", with: " "), "1,5 ч")
        equal(Fmt.exact(5400, locale: Loc.locale(for: "en")).replacingOccurrences(of: "\u{a0}", with: " "), "1.5 hr")
        equal(Fmt.brief(5415, locale: Loc.locale(for: "en")), "1:30:15")
        equal(Fmt.brief(900, locale: Loc.locale(for: "en")), Fmt.exact(900, locale: Loc.locale(for: "en")))
    }
    await test("the digits are 0–9 in every language") {
        defer { Loc.apply(.system) }
        for language in AppLanguage.all {
            Loc.apply(language)
            let texts = [Fmt.exact(5400), Fmt.words(900), Fmt.duration(27_480), Fmt.percent(10), Fmt.day(Date()), Fmt.time(Date(timeIntervalSinceReferenceDate: 0))]
            for text in texts { expect(!text.unicodeScalars.contains { $0.properties.numericType == .decimal && !("0"..."9").contains($0) }, "\(language.rawValue): \(text)") }
            expect(texts.allSatisfy { !$0.isEmpty }, language.rawValue)
        }
    }
    await test("Arabic and Hebrew go from right to left") {
        defer { Loc.apply(.system) }
        for language in AppLanguage.all {
            Loc.apply(language)
            equal(Loc.isRightToLeft, [.ar, .he].contains(language), language.rawValue)
        }
    }
    await test("the time of day: seconds only when they are not zero") {
        let kyiv = calendar("Europe/Kyiv")
        var parts = Locale.Components(identifier: "en_US"); parts.hourCycle = .zeroToTwentyThree
        let day = Locale(components: parts)
        parts.hourCycle = .oneToTwelve
        let half = Locale(components: parts)
        func text(_ date: Date, _ locale: Locale) -> String { Fmt.time(date, locale: locale, calendar: kyiv).replacingOccurrences(of: "\u{202f}", with: " ") }
        equal(text(date(kyiv, 2026, 12, 22, 20, 22), day), "20:22")
        equal(text(date(kyiv, 2026, 12, 22, 2, 5, 7), day), "02:05:07")
        equal(text(date(kyiv, 2026, 12, 22, 20, 22), half), "8:22 PM")
        equal(text(date(kyiv, 2026, 12, 22, 20, 22, 5), half), "8:22:05 PM")
        equal(Fmt.time(date(kyiv, 2026, 12, 22, 20, 22, 5), seconds: false, locale: day, calendar: kyiv), "20:22")
    }
    await test("countdown texts") {
        equal(Fmt.countdown(3600 + 39 * 60 + 58), "1:39:58")
        equal(Fmt.countdown(60), "01:00")
        equal(Fmt.countdown(5), "00:05")
        equal(Fmt.countdown(-3), "00:00")
        equal(Fmt.countdown(3600), "1:00:00")
        equal(Fmt.plainCountdown(60), "1:00")
        equal(Fmt.menuBarNumber(39 * 60 - 20), "39")
        equal(Fmt.menuBarNumber(3600 + 39 * 60), "1:39")
        equal(Fmt.menuBarNumber(45), "00:45")
    }
}
