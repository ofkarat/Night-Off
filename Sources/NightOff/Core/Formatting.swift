// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// Times, dates and durations. Units and their plural forms come from macOS, in the language of the app.
enum Fmt {
    static var is24Hour: Bool { is24Hour(Loc.locale) }
    static func is24Hour(_ locale: Locale) -> Bool { [.zeroToTwentyThree, .oneToTwentyFour].contains(locale.hourCycle) }

    // MARK: Time of day and date

    /// "02:30" (or "2:30 AM" with a 12-hour clock); with seconds only when they are not zero.
    /// "seconds: false" leaves them out all the same.
    static func time(_ date: Date, seconds: Bool = true, locale: Locale = Loc.locale, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let h = parts.hour ?? 0, m = parts.minute ?? 0, s = seconds ? parts.second ?? 0 : 0
        guard is24Hour(locale) else {
            var style = Date.FormatStyle(date: .omitted, time: s == 0 ? .shortened : .standard, locale: locale)
            style.timeZone = calendar.timeZone
            return date.formatted(style)
        }
        return s == 0 ? String(format: "%02d:%02d", h, m) : String(format: "%02d:%02d:%02d", h, m, s)
    }

    /// "Wednesday, December 23", in the order of the language.
    static func day(_ date: Date, short: Bool = false, calendar: Calendar = Loc.calendar) -> String {
        var style = Date.FormatStyle(locale: Loc.locale, calendar: calendar)
        style.timeZone = calendar.timeZone
        let text = date.formatted(short ? style.day().month(.wide) : style.weekday(.wide).day().month(.wide))
        return short ? text : capitalized(text)
    }

    static func capitalized(_ text: String) -> String { text.prefix(1).uppercased(with: Loc.locale) + text.dropFirst() }

    // MARK: Countdown

    /// "1:39:58" or "39:58".
    static func countdown(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%02d:%02d", s / 60, s % 60)
    }

    /// The same without a leading zero, for running text: "1:00".
    static func plainCountdown(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return s >= 3600 ? countdown(s) : String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: Durations

    private static func unit(_ seconds: Int, _ unit: Duration.UnitsFormatStyle.Unit, wide: Bool, _ locale: Locale) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [unit], width: wide ? .wide : .abbreviated).locale(locale))
    }

    private static func join(_ parts: [String], _ locale: Locale) -> String {
        let language = locale.language.languageCode?.identifier ?? ""
        return parts.joined(separator: ["ja", "zh"].contains(language) ? "" : " ")
    }

    /// "2 d 7 h", "7 h 38 min" (rounded up to a minute) or "45 s".
    static func duration(_ seconds: Int, locale: Locale = Loc.locale) -> String {
        guard seconds >= 60 else { return unit(max(seconds, 0), .seconds, wide: false, locale) }
        let minutes = (seconds + 59) / 60
        let d = minutes / 1440, h = minutes / 60 % 24, m = minutes % 60
        var parts: [String] = []
        if d > 0 { parts.append(unit(d * 86400, .days, wide: false, locale)) }
        if h > 0 { parts.append(unit(h * 3600, .hours, wide: false, locale)) }
        if m > 0, d == 0 { parts.append(unit(m * 60, .minutes, wide: false, locale)) }
        return join(parts, locale)
    }

    /// The exact length for a button: "15 min", "1.5 h", "1 h 15 min 30 s".
    static func exact(_ seconds: Int, locale: Locale = Loc.locale) -> String {
        let h = seconds / 3600, m = seconds / 60 % 60, s = seconds % 60
        if h > 0, m == 30, s == 0 {
            let style = Measurement<UnitDuration>.FormatStyle(width: .abbreviated, locale: locale, usage: .asProvided,
                                                              numberFormatStyle: .number.precision(.fractionLength(1)).locale(locale))
            return Measurement(value: Double(h) + 0.5, unit: UnitDuration.hours).formatted(style)
        }
        var parts: [String] = []
        if h > 0 { parts.append(unit(h * 3600, .hours, wide: false, locale)) }
        if m > 0 { parts.append(unit(m * 60, .minutes, wide: false, locale)) }
        if s > 0 || parts.isEmpty { parts.append(unit(s, .seconds, wide: false, locale)) }
        return join(parts, locale)
    }

    /// The same for a narrow button: hours, minutes and seconds together are too long for it in words, "1:15:30".
    static func brief(_ seconds: Int, locale: Locale = Loc.locale) -> String {
        seconds >= 3600 && seconds / 60 % 60 > 0 && seconds % 60 > 0 ? countdown(seconds) : exact(seconds, locale: locale)
    }

    /// "+15 min". In right-to-left languages marks keep the plus in front of the number and the number in front of the unit.
    static func plus(_ seconds: Int) -> String { plusSign + brief(seconds) }
    private static var plusSign: String { Loc.isRightToLeft ? "\u{200F}\u{200E}+" : "+" }

    /// "1 minute", "30 seconds", "5 minutes".
    static func words(_ seconds: Int, locale: Locale = Loc.locale) -> String {
        seconds % 60 == 0 ? unit(seconds, .minutes, wide: true, locale) : unit(seconds, .seconds, wide: true, locale)
    }

    /// "+15 minutes".
    static func plusWords(_ seconds: Int) -> String { plusSign + words(seconds) }

    static func percent(_ value: Int, locale: Locale = Loc.locale) -> String {
        (Double(value) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    // MARK: Menu bar

    /// The menu bar text: minutes while there is time, seconds in the last minute.
    static func menuBar(_ seconds: Int, bySeconds: Bool = true) -> String {
        seconds <= 60 && bySeconds ? countdown(seconds) : duration(max(seconds, 60))
    }

    /// The same without words, for a crowded menu bar: "39", "1:39", and "00:45" in the last minute.
    static func menuBarNumber(_ seconds: Int, bySeconds: Bool = true) -> String {
        if seconds <= 60, bySeconds { return countdown(seconds) }
        let minutes = (max(seconds, 60) + 59) / 60
        return minutes < 60 ? String(minutes) : String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    // MARK: Lists

    static var comma: String {
        switch Loc.locale.language.languageCode?.identifier {
        case "ja", "zh": return "、"
        case "ar": return "، "
        default: return ", "
        }
    }

    /// "Sleep, lock, pause".
    static func list(_ words: [String]) -> String { capitalized(words.joined(separator: comma)) }
}
