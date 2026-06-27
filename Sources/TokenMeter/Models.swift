import Foundation

/// The kind of provider determines which usage endpoint and request shape is used.
enum ProviderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case openAI
    case anthropic
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .custom: return "Custom"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI: return "https://api.openai.com"
        case .anthropic: return "https://api.anthropic.com"
        case .custom: return ""
        }
    }
}

/// A configured provider. The API key itself is NOT stored here — it lives in the
/// macOS Keychain, keyed by `id`. Only non-secret metadata is persisted to UserDefaults.
struct Provider: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var kind: ProviderKind
    var baseURL: String
    var enabled: Bool = true

    // --- Custom-provider configuration (ignored for built-in kinds) ---
    /// Path appended to baseURL, e.g. "/v1/usage".
    var usagePath: String = ""
    /// HTTP header used to send the key, e.g. "Authorization" or "x-api-key".
    var authHeaderName: String = "Authorization"
    /// Prefix placed before the key in the header value, e.g. "Bearer ".
    var authValuePrefix: String = "Bearer "
    /// JSON keys whose numeric values are summed as input tokens.
    var inputTokenKeys: [String] = []
    /// JSON keys whose numeric values are summed as output tokens.
    var outputTokenKeys: [String] = []

    /// Resolved set of JSON keys to sum for input tokens, per provider kind.
    var effectiveInputKeys: [String] {
        switch kind {
        case .openAI:
            return ["input_tokens"]
        case .anthropic:
            return ["uncached_input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
        case .custom:
            return inputTokenKeys
        }
    }

    /// Resolved set of JSON keys to sum for output tokens, per provider kind.
    var effectiveOutputKeys: [String] {
        switch kind {
        case .openAI, .anthropic:
            return ["output_tokens"]
        case .custom:
            return outputTokenKeys
        }
    }
}

/// A point-in-time usage reading for one provider.
struct UsageSnapshot: Identifiable, Equatable, Sendable {
    let id: UUID            // matches the provider id
    var providerName: String
    var inputTokens: Int = 0
    var outputTokens: Int = 0
    var error: String? = nil
    var fetchedAt: Date = Date()

    var totalTokens: Int { inputTokens + outputTokens }
}

/// Number formatting helpers shared across views.
enum Formatters {
    static func compact(_ n: Int) -> String {
        let d = Double(n)
        if d >= 1_000_000 { return String(format: "%.1fM", d / 1_000_000) }
        if d >= 1_000 { return String(format: "%.1fK", d / 1_000) }
        return "\(n)"
    }

    static func full(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
