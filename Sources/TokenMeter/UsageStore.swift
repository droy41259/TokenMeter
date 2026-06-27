import Foundation
import SwiftUI

/// Owns provider configuration, persistence, polling, and the latest usage snapshots.
@MainActor
final class UsageStore: ObservableObject {
    @Published var providers: [Provider] = []
    @Published var snapshots: [UUID: UsageSnapshot] = [:]
    @Published var isRefreshing = false
    @Published var lastRefresh: Date? = nil

    /// How often to poll, in minutes. Persisted to UserDefaults.
    @Published var refreshMinutes: Int = (UserDefaults.standard.object(forKey: "refreshMinutes") as? Int) ?? 30 {
        didSet { UserDefaults.standard.set(refreshMinutes, forKey: "refreshMinutes") }
    }

    private let service = UsageService()
    private let providersKey = "providers.v1"
    private var timer: Timer?

    init() {
        load()
        if providers.isEmpty {
            providers = Self.defaultProviders()
            save()
        }
        startTimer()
    }

    static func defaultProviders() -> [Provider] {
        [
            Provider(name: "OpenAI", kind: .openAI, baseURL: ProviderKind.openAI.defaultBaseURL, enabled: false),
            Provider(name: "Anthropic", kind: .anthropic, baseURL: ProviderKind.anthropic.defaultBaseURL, enabled: false)
        ]
    }

    // MARK: - Persistence

    func load() {
        guard let data = UserDefaults.standard.data(forKey: providersKey),
              let decoded = try? JSONDecoder().decode([Provider].self, from: data) else { return }
        providers = decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(providers) {
            UserDefaults.standard.set(data, forKey: providersKey)
        }
    }

    // MARK: - CRUD

    func upsert(_ provider: Provider, apiKey: String?) {
        if let idx = providers.firstIndex(where: { $0.id == provider.id }) {
            providers[idx] = provider
        } else {
            providers.append(provider)
        }
        if let apiKey, !apiKey.isEmpty {
            Keychain.set(apiKey, for: provider.id)
        }
        save()
    }

    func remove(_ provider: Provider) {
        providers.removeAll { $0.id == provider.id }
        snapshots[provider.id] = nil
        Keychain.delete(for: provider.id)
        save()
    }

    func apiKey(for provider: Provider) -> String {
        Keychain.get(for: provider.id) ?? ""
    }

    func hasKey(for provider: Provider) -> Bool {
        !apiKey(for: provider).isEmpty
    }

    // MARK: - Totals

    var totalTokens: Int {
        snapshots.values.reduce(0) { $0 + $1.totalTokens }
    }

    var enabledProviders: [Provider] {
        providers.filter(\.enabled)
    }

    // MARK: - Refresh

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let jobs: [(Provider, String)] = enabledProviders.map { ($0, apiKey(for: $0)) }

        let results: [UsageSnapshot] = await withTaskGroup(of: UsageSnapshot.self) { group in
            for (provider, key) in jobs {
                group.addTask { [service] in
                    do {
                        return try await service.fetch(provider: provider, apiKey: key)
                    } catch {
                        return UsageSnapshot(id: provider.id,
                                             providerName: provider.name,
                                             error: error.localizedDescription)
                    }
                }
            }
            var collected: [UsageSnapshot] = []
            for await snap in group { collected.append(snap) }
            return collected
        }

        for snap in results {
            snapshots[snap.id] = snap
        }
        lastRefresh = Date()
    }

    /// (Re)start the polling timer and trigger an immediate refresh.
    func startTimer() {
        timer?.invalidate()
        let interval = TimeInterval(max(1, refreshMinutes) * 60)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { await self?.refresh() }
        }
        Task { await refresh() }
    }
}
