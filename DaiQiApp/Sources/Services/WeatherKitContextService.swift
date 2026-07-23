import CoreLocation
import Foundation
import MapKit
import WeatherKit

actor WeatherKitContextService: WeatherContextProviding {
    func context(
        for destination: String,
        departureAt: Date
    ) async throws -> WeatherContextSummary? {
        let query = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return nil }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = [.address, .pointOfInterest]
        let response = try await MKLocalSearch(request: request).start()
        guard let location = response.mapItems.first?.placemark.location else { return nil }

        let weather = try await WeatherService.shared.weather(for: location)
        if let day = weather.dailyForecast.first(where: {
            Calendar.current.isDate($0.date, inSameDayAs: departureAt)
        }) {
            let high = day.highTemperature.converted(to: .celsius).value
            let low = day.lowTemperature.converted(to: .celsius).value
            let chance = day.precipitationChance
            return WeatherContextSummary(
                destination: query,
                forecastDate: day.date,
                summary: "預估高溫 \(high.formatted(.number.precision(.fractionLength(0))))°C、低溫 \(low.formatted(.number.precision(.fractionLength(0))))°C，降雨機率 \((chance * 100).formatted(.number.precision(.fractionLength(0))))%。",
                symbolName: day.symbolName,
                precipitationChance: chance
            )
        }

        let current = weather.currentWeather
        let temperature = current.temperature.converted(to: .celsius).value
        return WeatherContextSummary(
            destination: query,
            forecastDate: current.date,
            summary: "目前約 \(temperature.formatted(.number.precision(.fractionLength(0))))°C；出發日尚未進入每日預報範圍。",
            symbolName: current.symbolName,
            precipitationChance: nil
        )
    }
}
