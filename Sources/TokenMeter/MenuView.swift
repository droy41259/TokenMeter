import SwiftUI
import AppKit

/// The popover shown when the menu bar item is clicked.
struct MenuView: View {
    @EnvironmentObject var store: UsageStore
    @State private var showingManage = false

    var body: some View {
        Group {
            if showingManage {
                ManageProvidersView(showingManage: $showingManage)
            } else {
                summary
            }
        }
        .padding(12)
        .frame(width: 320)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tokens this month")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.full(store.totalTokens))
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                }
                Spacer()
                Button {
                    Task { await store.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .disabled(store.isRefreshing)
                .help("Refresh now")
            }

            Divider()

            if store.enabledProviders.isEmpty {
                Text("No providers enabled.\nOpen settings (gear) to add an API key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
            } else {
                ForEach(store.enabledProviders) { provider in
                    ProviderRow(provider: provider, snapshot: store.snapshots[provider.id])
                }
            }

            Divider()

            HStack {
                if store.isRefreshing {
                    ProgressView().controlSize(.small)
                    Text("Refreshing…").font(.caption).foregroundStyle(.secondary)
                } else if let last = store.lastRefresh {
                    Text("Updated \(last.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Not yet refreshed").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    showingManage = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Manage providers")

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
            }
        }
    }
}

/// A single provider's usage line.
struct ProviderRow: View {
    let provider: Provider
    let snapshot: UsageSnapshot?

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 8, height: 8)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 1) {
                Text(provider.name)
                    .font(.system(size: 13, weight: .medium))
                detail
            }

            Spacer()

            Text(Formatters.compact(snapshot?.totalTokens ?? 0))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(snapshot?.error == nil ? .primary : .secondary)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let error = snapshot?.error {
            Text(error)
                .font(.caption2)
                .foregroundStyle(.red)
                .lineLimit(2)
        } else if let snapshot {
            Text("in \(Formatters.compact(snapshot.inputTokens)) · out \(Formatters.compact(snapshot.outputTokens))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else {
            Text("—")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var dotColor: Color {
        switch provider.kind {
        case .openAI: return .green
        case .anthropic: return .orange
        case .custom: return .blue
        }
    }
}
