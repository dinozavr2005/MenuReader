//
//  ExchangeRateService.swift
//  MenuReader
//
//  Сервис курса ZAR → RUB (бесплатный API, без ключа).
//

import Foundation

actor ExchangeRateService {
    static let shared = ExchangeRateService()
    private let url = URL(string: "https://open.er-api.com/v6/latest/ZAR")!
    private var cachedRate: Double?
    private var cacheDate: Date?
    private let cacheValidity: TimeInterval = 10800 // 3 часа

    private init() {}

    /// Курс: 1 ZAR = rate RUB
    func zarToRubRate() async throws -> Double {
        if let rate = cachedRate, let date = cacheDate, Date().timeIntervalSince(date) < cacheValidity {
            return rate
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(ERApiResponse.self, from: data)
        guard let rub = decoded.rates["RUB"] else {
            throw ExchangeRateError.currencyNotFound
        }
        cachedRate = rub
        cacheDate = Date()
        return rub
    }

    func convertZarToRub(amountZar: Double) async throws -> Double {
        let rate = try await zarToRubRate()
        return amountZar * rate
    }
}

private struct ERApiResponse: Decodable {
    let result: String
    let rates: [String: Double]
}

enum ExchangeRateError: Error {
    case currencyNotFound
}
