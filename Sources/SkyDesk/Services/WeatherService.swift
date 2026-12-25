import Foundation

public protocol WeatherProvider {
    var providerName: String { get }
    func fetchWeather(for city: City) async throws -> WeatherSnapshot
}

public enum WeatherServiceError: LocalizedError {
    case invalidURL
    case networkFailure(String)
    case decodingFailure(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "无法构建天气请求地址"
        case .networkFailure(let msg): return "天气服务连接失败: \(msg)"
        case .decodingFailure(let msg): return "天气数据解析失败: \(msg)"
        }
    }
}

/// Zero-backend, no-API-key provider backed by Open-Meteo.
/// Ready to be swapped or paired with Apple WeatherKit when signing for Mac App Store distribution.
public final class OpenMeteoWeatherProvider: WeatherProvider {
    public let providerName = "Open-Meteo"
    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    private struct APIResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double?
            let apparent_temperature: Double?
            let relative_humidity_2m: Double?
            let is_day: Int?
            let weather_code: Int?
            let wind_speed_10m: Double?
            let wind_direction_10m: Double?
        }

        struct Hourly: Decodable {
            let time: [String]?
            let precipitation: [Double]?
            let precipitation_probability: [Int]?
            let uv_index: [Double]?
        }

        struct Daily: Decodable {
            let sunrise: [String]?
            let sunset: [String]?
        }

        let current: Current
        let hourly: Hourly?
        let daily: Daily?
    }

    public func fetchWeather(for city: City) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", city.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", city.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,wind_speed_10m,wind_direction_10m"),
            URLQueryItem(name: "hourly", value: "precipitation,precipitation_probability,uv_index"),
            URLQueryItem(name: "daily", value: "sunrise,sunset"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timezone", value: "auto")
        ]

        guard let url = components?.url else {
            throw WeatherServiceError.invalidURL
        }

        let data: Data
        do {
            let (respData, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw WeatherServiceError.networkFailure("HTTP \(http.statusCode)")
            }
            data = respData
        } catch let err as WeatherServiceError {
            throw err
        } catch {
            throw WeatherServiceError.networkFailure(error.localizedDescription)
        }

        do {
            let decoded = try JSONDecoder().decode(APIResponse.self, from: data)
            let cur = decoded.current
            let wmo = cur.weather_code ?? 0
            let isDay = (cur.is_day ?? 1) == 1
            let windKmh = cur.wind_speed_10m ?? 6.0
            let windDeg = cur.wind_direction_10m ?? 210.0

            let (nextHourPrecip, nextHourProb, currentUV) = extractNextHourStats(
                hourly: decoded.hourly,
                timeZone: city.timeZone
            )

            let kind = Self.mapWMOCode(wmo, isDay: isDay, windSpeedKmh: windKmh)

            return WeatherSnapshot(
                city: city,
                kind: kind,
                temperatureC: cur.temperature_2m ?? 18.0,
                apparentTemperatureC: cur.apparent_temperature ?? (cur.temperature_2m ?? 18.0),
                humidityPercent: Int(round(cur.relative_humidity_2m ?? 50.0)),
                windSpeedKmh: windKmh,
                windDirectionDeg: windDeg,
                uvIndex: currentUV,
                isDay: isDay,
                wmoCode: wmo,
                precipitationNextHourMM: nextHourPrecip,
                precipitationProbabilityNextHour: nextHourProb,
                sunriseISO: decoded.daily?.sunrise?.first,
                sunsetISO: decoded.daily?.sunset?.first,
                updatedAt: Date(),
                providerName: providerName
            )
        } catch {
            throw WeatherServiceError.decodingFailure(error.localizedDescription)
        }
    }

    private func extractNextHourStats(hourly: APIResponse.Hourly?, timeZone: TimeZone) -> (Double, Int, Double) {
        guard let hourly = hourly else { return (0, 0, 2.0) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let currentHour = cal.component(.hour, from: Date())
        let nextHour = min(23, currentHour + 1)

        let precipList = hourly.precipitation ?? []
        let probList = hourly.precipitation_probability ?? []
        let uvList = hourly.uv_index ?? []

        let nextPrecip = nextHour < precipList.count ? precipList[nextHour] : 0.0
        let nextProb = nextHour < probList.count ? probList[nextHour] : 0
        let uv = currentHour < uvList.count ? uvList[currentHour] : 2.0

        return (nextPrecip, nextProb, uv)
    }

    public static func mapWMOCode(_ code: Int, isDay: Bool, windSpeedKmh: Double) -> WeatherKind {
        switch code {
        case 0, 1:
            if windSpeedKmh >= 28 { return .windLeaves }
            return isDay ? .sunny : .clearNight
        case 2:
            if windSpeedKmh >= 30 { return .windLeaves }
            return isDay ? .partlyCloudy : .clearNight
        case 3:
            if windSpeedKmh >= 30 { return .windLeaves }
            return .cloudy
        case 45, 48:
            return .fog
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
            return .rain
        case 71, 73, 75, 77, 85, 86:
            return .snow
        case 95, 96, 99:
            return .storm
        default:
            return isDay ? .partlyCloudy : .clearNight
        }
    }
}

/// Optional online city search via Open-Meteo Geocoding API (no key required) to supplement the built-in CityCatalog.
public final class RemoteCitySearcher {
    private struct GeoResponse: Decodable {
        struct Item: Decodable {
            let id: Int
            let name: String
            let country: String?
            let admin1: String?
            let latitude: Double
            let longitude: Double
            let timezone: String?
        }
        let results: [Item]?
    }

    public func search(query: String) async -> [City] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var comps = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        comps?.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "zh"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = comps?.url else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let resp = try JSONDecoder().decode(GeoResponse.self, from: data)
            return (resp.results ?? []).map { item in
                let regionParts = [item.country, item.admin1].compactMap { $0 }.filter { !$0.isEmpty }
                return City(
                    id: "geo_\(item.id)",
                    nameCN: item.name,
                    nameEN: item.name,
                    region: regionParts.joined(separator: " · "),
                    latitude: item.latitude,
                    longitude: item.longitude,
                    timeZoneIdentifier: item.timezone ?? TimeZone.current.identifier
                )
            }
        } catch {
            return []
        }
    }
}
