// Weather from Open-Meteo (free, no account). Asked only once the user has
// typed a place; the place's name and position are all that is sent. This
// is the pure part: the addresses, reading the answers, and the units.

import Foundation

/// What the sky is like: which small picture is drawn.
public enum Sky: String, Equatable {
    case clear, partly, cloudy, fog, rain, snow, storm
}

public struct DayAhead: Equatable {
    public var day: Day
    public var sky: Sky
    public var high: Double
    public var low: Double

    public init(day: Day, sky: Sky, high: Double, low: Double) {
        self.day = day
        self.sky = sky
        self.high = high
        self.low = low
    }
}

/// Temperatures are in °C.
public struct WeatherReport: Equatable {
    /// The place's own name, as the service spells it.
    public var place: String
    /// Its country's two letters.
    public var country: String
    public var now: Double
    public var feels: Double
    public var sky: Sky
    /// In English: `tr` where shown.
    public var words: String
    public var isDay: Bool
    /// Today, then the next `Weather.days`.
    public var days: [DayAhead]

    public init(place: String, country: String, now: Double, feels: Double, sky: Sky, words: String, isDay: Bool, days: [DayAhead]) {
        self.place = place
        self.country = country
        self.now = now
        self.feels = feels
        self.sky = sky
        self.words = words
        self.isDay = isDay
        self.days = days
    }
}

public enum WeatherTrouble: Error, Equatable {
    case noSuchPlace
    case offline
}

public struct WeatherPlace: Equatable {
    public var name: String
    public var country: String
    public var latitude: Double
    public var longitude: Double

    public init(name: String, country: String, latitude: Double, longitude: Double) {
        self.name = name
        self.country = country
        self.latitude = latitude
        self.longitude = longitude
    }
}

public enum Weather {
    /// Days shown after today.
    public static let days = 3
    /// Asked again after this long (ms), and sooner after a failure.
    public static let freshMs = 30 * 60_000
    public static let retryMs = 20_000

    /// A WMO weather code's picture and words (in English).
    public static func describe(_ code: Int) -> (sky: Sky, words: String) {
        switch code {
        case 0: return (.clear, "Clear sky")
        case 1: return (.clear, "Mostly clear")
        case 2: return (.partly, "Partly cloudy")
        case 3: return (.cloudy, "Cloudy")
        case 45, 48: return (.fog, "Fog")
        case 51...57: return (.rain, "Drizzle")
        case 61, 63, 66: return (.rain, "Rain")
        case 65, 67: return (.rain, "Heavy rain")
        case 80...82: return (.rain, "Showers")
        case 71...77, 85, 86: return (.snow, "Snow")
        case 95...99: return (.storm, "Thunderstorm")
        default: return (.cloudy, "Cloudy")
        }
    }

    /// "12°", in the user's unit.
    public static func degrees(_ celsius: Double, fahrenheit: Bool) -> String {
        let t = fahrenheit ? celsius * 9 / 5 + 32 : celsius
        // Never "-0°".
        return "\(Int(t.rounded()))°"
    }

    /// "12°C": for the one that stands alone.
    public static func degreesUnit(_ celsius: Double, fahrenheit: Bool) -> String {
        degrees(celsius, fahrenheit: fahrenheit) + (fahrenheit ? "F" : "C")
    }

    /// Where people read temperatures in °F.
    static let fahrenheitCountries: Set<String> = ["US", "PR", "GU", "VI", "AS", "MP", "BS", "KY", "LR", "PW", "FM", "MH"]

    /// Whether to show °F: as chosen, or as they do in the place's country.
    public static func fahrenheit(_ unit: TempUnit, country: String) -> Bool {
        switch unit {
        case .celsius: return false
        case .fahrenheit: return true
        case .auto: return fahrenheitCountries.contains(country)
        }
    }

    /// Whether to ask again on opening the tab.
    public static func stale(asked: Int?, failed: Bool, now: Int) -> Bool {
        guard let asked = asked else { return true }
        return now - asked >= (failed ? retryMs : freshMs)
    }

    // MARK: The addresses

    public static func placeAddress(_ asked: String) -> String {
        "https://geocoding-api.open-meteo.com/v1/search?name=\(NetRules.encode(asked))&count=1&language=en&format=json"
    }

    public static func forecastAddress(latitude: Double, longitude: Double) -> String {
        "https://api.open-meteo.com/v1/forecast?latitude=\(String(format: "%.2f", latitude))&longitude=\(String(format: "%.2f", longitude))"
            + "&current=temperature_2m,apparent_temperature,weather_code,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=\(days + 1)"
    }

    // MARK: Reading the answers

    private static func number(_ v: Any?) -> Double? {
        // A true or false is no number, though JSON's reader hands both out as one type.
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
    }

    private static func whole(_ v: Any?) -> Int? {
        guard let d = number(v), d == d.rounded(), abs(d) < 1e9 else { return nil }
        return Int(d)
    }

    /// The best match.
    public static func parsePlace(_ json: Any?) -> WeatherPlace? {
        guard let top = json as? [String: Any], let hit = (top["results"] as? [Any])?.first as? [String: Any],
              let name = hit["name"] as? String, let lat = number(hit["latitude"]), let lon = number(hit["longitude"]) else { return nil }
        return WeatherPlace(name: name, country: hit["country_code"] as? String ?? "", latitude: lat, longitude: lon)
    }

    /// "2026-12-07"
    static func parseDay(_ s: String) -> Day? {
        let parts = s.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, let y = parts[0], let m = parts[1], let d = parts[2], (1...12).contains(m), (1...31).contains(d) else { return nil }
        return Day(year: y, month: m, day: d)
    }

    public static func parseReport(_ place: WeatherPlace, _ json: Any?) -> WeatherReport? {
        guard let top = json as? [String: Any], let now = top["current"] as? [String: Any], let code = whole(now["weather_code"]),
              let daily = top["daily"] as? [String: Any], let dates = daily["time"] as? [Any], let codes = daily["weather_code"] as? [Any],
              let highs = daily["temperature_2m_max"] as? [Any], let lows = daily["temperature_2m_min"] as? [Any],
              let temp = number(now["temperature_2m"]), let feels = number(now["apparent_temperature"]) else { return nil }
        var ahead: [DayAhead] = []
        for i in dates.indices {
            guard let day = (dates[i] as? String).flatMap(parseDay), i < codes.count, i < highs.count, i < lows.count,
                  let c = whole(codes[i]), let high = number(highs[i]), let low = number(lows[i]) else { continue }
            ahead.append(DayAhead(day: day, sky: describe(c).sky, high: high, low: low))
        }
        let (sky, words) = describe(code)
        return WeatherReport(place: place.name, country: place.country, now: temp, feels: feels, sky: sky, words: words,
                             isDay: whole(now["is_day"]) != 0, days: ahead)
    }

    /// Where the place called `asked` is. `json` fetches an address and
    /// gives what it holds, nil when there was no answer.
    public static func find(_ asked: String, json: (String) -> Any?) -> Result<WeatherPlace, WeatherTrouble> {
        guard let found = json(placeAddress(asked)) else { return .failure(.offline) }
        guard let place = parsePlace(found) else { return .failure(.noSuchPlace) }
        return .success(place)
    }

    /// The weather at a place.
    public static func report(at place: WeatherPlace, json: (String) -> Any?) -> Result<WeatherReport, WeatherTrouble> {
        guard let report = parseReport(place, json(forecastAddress(latitude: place.latitude, longitude: place.longitude))) else {
            return .failure(.offline)
        }
        return .success(report)
    }

    /// Asks for the weather at `asked`: where it is, then what it is like
    /// there. With a `known` place (found before, or a position from the
    /// settings) the place isn't looked up again.
    public static func lookUp(_ asked: String, known: WeatherPlace? = nil, json: (String) -> Any?) -> Result<WeatherReport, WeatherTrouble> {
        if let place = known { return report(at: place, json: json) }
        switch find(asked, json: json) {
        case .failure(let t): return .failure(t)
        case .success(let place): return report(at: place, json: json)
        }
    }
}
