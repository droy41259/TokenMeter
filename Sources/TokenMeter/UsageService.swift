import Foundation

/// Fetches month-to-date token usage from a provider's usage/billing endpoint.
///
/// The parsing strategy is intentionally tolerant: rather than decoding a strict
/// schema (which differs per provider and changes over time), we recursively walk
/// the JSON response and sum every numeric value found under a configured set of
/// keys. This handles paginated/bucketed responses (arrays of daily results) with
/// no extra code and degrades gracefully when a provider tweaks its shape.
struct UsageService: Sendable {

    enum ServiceError: LocalizedError {
        case missingKey
        case badURL
        case http(Int, String)
        case notHTTP

        var errorDescription: String? {
            switch self {
            case .missingKey: return "No API key set"
            case .badURL: return "Invalid base URL"
            case .http(let code, let body):
                let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
                return "HTTP \(code): \(trimmed.prefix(160))"
            case .notHTTP: return "No HTTP response"
            }
        }
    }

    func fetch(provider: Provider, apiKey: String) async throws -> UsageSnapshot {
        guard !apiKey.isEmpty else { throw ServiceError.missingKey }
        let request = try buildRequest(provider: provider, apiKey: apiKey)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ServiceError.notHTTP }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw ServiceError.http(http.statusCode, body)
        }

        let json = try JSONSerialization.jsonObject(with: data)
        let input = Self.sumKeys(json, keys: Set(provider.effectiveInputKeys))
        let output = Self.sumKeys(json, keys: Set(provider.effectiveOutputKeys))
        return UsageSnapshot(id: provider.id,
                             providerName: provider.name,
                             inputTokens: input,
                             outputTokens: output)
    }

    private func buildRequest(provider: Provider, apiKey: String) throws -> URLRequest {
        let monthStart = Calendar.current.startOfMonth(for: Date())
        guard var components = URLComponents(string: provider.baseURL) else {
            throw ServiceError.badURL
        }

        switch provider.kind {
        case .openAI:
            // Admin usage API — requires an *Admin* API key (org-level).
            components.path = "/v1/organization/usage/completions"
            components.queryItems = [
                URLQueryItem(name: "start_time", value: String(Int(monthStart.timeIntervalSince1970))),
                URLQueryItem(name: "bucket_width", value: "1d"),
                URLQueryItem(name: "limit", value: "31")
            ]
            guard let url = components.url else { throw ServiceError.badURL }
            var req = URLRequest(url: url)
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            return req

        case .anthropic:
            // Usage report API — requires an Admin API key (sk-ant-admin...).
            components.path = "/v1/organizations/usage_report/messages"
            let iso = ISO8601DateFormatter()
            components.queryItems = [
                URLQueryItem(name: "starting_at", value: iso.string(from: monthStart)),
                URLQueryItem(name: "bucket_width", value: "1d"),
                URLQueryItem(name: "limit", value: "31")
            ]
            guard let url = components.url else { throw ServiceError.badURL }
            var req = URLRequest(url: url)
            req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            return req

        case .custom:
            components.path = provider.usagePath
            guard let url = components.url else { throw ServiceError.badURL }
            var req = URLRequest(url: url)
            let header = provider.authHeaderName.isEmpty ? "Authorization" : provider.authHeaderName
            req.setValue(provider.authValuePrefix + apiKey, forHTTPHeaderField: header)
            return req
        }
    }

    /// Recursively sum every numeric value stored under any key in `keys`.
    static func sumKeys(_ json: Any, keys: Set<String>) -> Int {
        guard !keys.isEmpty else { return 0 }
        var total = 0
        if let dict = json as? [String: Any] {
            for (key, value) in dict {
                if keys.contains(key), let number = value as? NSNumber, !(value is Bool) {
                    total += number.intValue
                } else {
                    total += sumKeys(value, keys: keys)
                }
            }
        } else if let array = json as? [Any] {
            for value in array {
                total += sumKeys(value, keys: keys)
            }
        }
        return total
    }
}

extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let comps = dateComponents([.year, .month], from: date)
        return self.date(from: comps) ?? date
    }
}
