import SwiftUI

/// Settings screen: enable/disable providers, set API keys, add custom providers,
/// and choose the polling interval.
struct ManageProvidersView: View {
    @EnvironmentObject var store: UsageStore
    @Binding var showingManage: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    showingManage = false
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                }
                .buttonStyle(.borderless)
                Spacer()
                Text("Providers").font(.headline)
                Spacer()
                // Invisible spacer to balance the Back button width.
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                    Text("Back")
                }
                .hidden()
            }

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(store.providers) { provider in
                        ProviderRowEditor(provider: provider)
                    }
                }
            }
            .frame(maxHeight: 360)

            Button {
                store.upsert(Provider(name: "New provider", kind: .custom, baseURL: ""), apiKey: nil)
            } label: {
                Label("Add custom provider", systemImage: "plus")
            }
            .buttonStyle(.borderless)

            Divider()

            HStack {
                Text("Refresh every").font(.caption)
                Stepper("\(store.refreshMinutes) min", value: $store.refreshMinutes, in: 1...720)
                    .onChange(of: store.refreshMinutes) { _ in store.startTimer() }
            }
        }
    }
}

/// One editable provider card.
struct ProviderRowEditor: View {
    @EnvironmentObject var store: UsageStore
    let provider: Provider

    @State private var draft: Provider
    @State private var apiKey: String = ""
    @State private var keyIsSet: Bool = false
    @State private var justSaved: Bool = false

    init(provider: Provider) {
        self.provider = provider
        _draft = State(initialValue: provider)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("", isOn: $draft.enabled)
                    .labelsHidden()
                    .help("Enable this provider")
                TextField("Name", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
                if provider.kind == .custom {
                    Button(role: .destructive) {
                        store.remove(provider)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .help("Delete provider")
                }
            }

            if draft.kind == .custom {
                TextField("Base URL (https://api.example.com)", text: $draft.baseURL)
                    .textFieldStyle(.roundedBorder)
                TextField("Usage path (/v1/usage)", text: $draft.usagePath)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    TextField("Auth header", text: $draft.authHeaderName)
                        .textFieldStyle(.roundedBorder)
                    TextField("Value prefix", text: $draft.authValuePrefix)
                        .textFieldStyle(.roundedBorder)
                }
                TextField("Input token keys (comma-separated)", text: keysBinding(\.inputTokenKeys))
                    .textFieldStyle(.roundedBorder)
                TextField("Output token keys (comma-separated)", text: keysBinding(\.outputTokenKeys))
                    .textFieldStyle(.roundedBorder)
            } else {
                Text(draft.kind.displayName + " · " + draft.baseURL)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            HStack {
                SecureField(keyIsSet ? "API key saved — type to replace" : "Paste API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Button(justSaved ? "Saved ✓" : "Save") {
                    store.upsert(draft, apiKey: apiKey.isEmpty ? nil : apiKey)
                    apiKey = ""
                    keyIsSet = store.hasKey(for: draft)
                    justSaved = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { justSaved = false }
                }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.10)))
        .onAppear { keyIsSet = store.hasKey(for: provider) }
    }

    /// Binding that maps a `[String]` key list to/from a comma-separated text field.
    private func keysBinding(_ keyPath: WritableKeyPath<Provider, [String]>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath].joined(separator: ", ") },
            set: { newValue in
                draft[keyPath: keyPath] = newValue
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
        )
    }
}
